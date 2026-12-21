use std::cell::UnsafeCell;
use std::mem::MaybeUninit;
use std::sync::Arc;
use std::sync::atomic::{AtomicUsize, Ordering};

/// A queue between two threads that never makes either of them wait.
///
/// The standard library's channel is not used, because a receiver there can be held up by a sender
/// that was interrupted halfway. The audio thread must never be.
///
/// Memory is allocated here only. The queue holds at least `capacity` items.
pub fn queue<T: Send>(capacity: usize) -> (Sender<T>, Receiver<T>) {
    // With a power of two, places stay in order when the counters pass their highest number.
    let slots = (0..capacity.next_power_of_two())
        .map(|_| UnsafeCell::new(MaybeUninit::uninit()))
        .collect();
    let ring = Arc::new(Ring {
        slots,
        added: AtomicUsize::new(0),
        taken: AtomicUsize::new(0),
    });
    let sender = Sender { ring: ring.clone() };
    (sender, Receiver { ring })
}

/// The end that adds items. There is only one, and adding needs `&mut`, so nothing else adds.
#[derive(Debug)]
pub struct Sender<T> {
    ring: Arc<Ring<T>>,
}

/// The end that takes items. There is only one, and taking needs `&mut`, so nothing else takes.
#[derive(Debug)]
pub struct Receiver<T> {
    ring: Arc<Ring<T>>,
}

#[derive(Debug)]
struct Ring<T> {
    slots: Box<[UnsafeCell<MaybeUninit<T>>]>,
    /// How many items were ever added. Only the sender changes it.
    added: AtomicUsize,
    /// How many items were ever taken. Only the receiver changes it.
    taken: AtomicUsize,
}

// SAFETY: the counters decide who may touch a slot. Those from `taken` up to `added` belong to the
// receiver and all others to the sender, so no slot is ever used by two threads at once. Items move
// from one thread to the other, which `T: Send` allows.
#[allow(unsafe_code)]
unsafe impl<T: Send> Sync for Ring<T> {}

impl<T> Ring<T> {
    fn slot(&self, count: usize) -> *mut MaybeUninit<T> {
        self.slots[count % self.slots.len()].get()
    }
}

impl<T> Sender<T> {
    /// Adds an item, or gives it back if the queue is full.
    pub fn push(&mut self, item: T) -> Result<(), T> {
        let added = self.ring.added.load(Ordering::Relaxed);
        // Pairs with the store in `pop`: the slot has been emptied before it is filled again.
        let taken = self.ring.taken.load(Ordering::Acquire);
        if added.wrapping_sub(taken) == self.ring.slots.len() {
            return Err(item);
        }
        // SAFETY: the queue is not full, so this slot is empty and belongs to the sender.
        #[allow(unsafe_code)]
        unsafe {
            self.ring.slot(added).write(MaybeUninit::new(item));
        }
        let added = added.wrapping_add(1);
        self.ring.added.store(added, Ordering::Release);
        Ok(())
    }
}

impl<T> Receiver<T> {
    /// Takes the oldest item, if there is one.
    pub fn pop(&mut self) -> Option<T> {
        let taken = self.ring.taken.load(Ordering::Relaxed);
        // Pairs with the store in `push`: the slot has been filled before it is read.
        if taken == self.ring.added.load(Ordering::Acquire) {
            return None;
        }
        // SAFETY: the queue is not empty, so this slot is filled and belongs to the receiver. It
        // counts as empty from the store below on, so the item is read only once.
        #[allow(unsafe_code)]
        let item = unsafe { self.ring.slot(taken).read().assume_init() };
        let taken = taken.wrapping_add(1);
        self.ring.taken.store(taken, Ordering::Release);
        Some(item)
    }
}

impl<T> Drop for Ring<T> {
    fn drop(&mut self) {
        let added = *self.added.get_mut();
        let mut taken = *self.taken.get_mut();
        while taken != added {
            // SAFETY: both ends are gone, and slots from `taken` up to `added` are filled.
            #[allow(unsafe_code)]
            unsafe {
                (*self.slot(taken)).assume_init_drop();
            }
            taken = taken.wrapping_add(1);
        }
    }
}

#[cfg(test)]
mod tests {
    use std::thread;

    use super::*;

    #[test]
    fn items_come_out_in_order() {
        let (mut sender, mut receiver) = queue(4);
        assert_eq!(receiver.pop(), None);
        for round in 0..10 {
            for item in 0..3 {
                assert_eq!(sender.push(round * 3 + item), Ok(()));
            }
            for item in 0..3 {
                assert_eq!(receiver.pop(), Some(round * 3 + item));
            }
            assert_eq!(receiver.pop(), None);
        }
    }

    #[test]
    fn a_full_queue_gives_the_item_back() {
        let (mut sender, mut receiver) = queue(3);
        for item in 0..4 {
            assert_eq!(sender.push(item), Ok(()));
        }
        assert_eq!(sender.push(4), Err(4));
        assert_eq!(receiver.pop(), Some(0));
        assert_eq!(sender.push(4), Ok(()));
    }

    #[test]
    fn counters_can_pass_their_highest_number() {
        let (mut sender, mut receiver) = queue(4);
        sender.ring.added.store(usize::MAX - 1, Ordering::Relaxed);
        sender.ring.taken.store(usize::MAX - 1, Ordering::Relaxed);
        for item in 0..4 {
            assert_eq!(sender.push(item), Ok(()));
        }
        assert_eq!(sender.push(4), Err(4));
        for item in 0..4 {
            assert_eq!(receiver.pop(), Some(item));
        }
        assert_eq!(receiver.pop(), None);
    }

    #[test]
    fn every_item_is_freed_exactly_once() {
        let counted = Arc::new(());
        let (mut sender, mut receiver) = queue(8);
        for _ in 0..6 {
            sender.push(counted.clone()).unwrap();
        }
        drop(receiver.pop());
        assert_eq!(Arc::strong_count(&counted), 6);
        drop(sender);
        assert_eq!(Arc::strong_count(&counted), 6);
        drop(receiver);
        assert_eq!(Arc::strong_count(&counted), 1);
    }

    #[test]
    fn nothing_is_lost_or_damaged_between_two_threads() {
        const ITEMS: u64 = 300_000;
        let (mut sender, mut receiver) = queue(8);
        let sending = thread::spawn(move || {
            for item in 0..ITEMS {
                // On the heap, so that a slot read too early or twice would crash.
                let mut waiting = Box::new(item);
                while let Err(refused) = sender.push(waiting) {
                    waiting = refused;
                    thread::yield_now();
                }
            }
        });
        for expected in 0..ITEMS {
            let item = loop {
                match receiver.pop() {
                    Some(item) => break item,
                    None => thread::yield_now(),
                }
            };
            assert_eq!(*item, expected);
        }
        sending.join().unwrap();
        assert!(receiver.pop().is_none());
    }
}
