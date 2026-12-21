final _numbered = RegExp(r'^(.*\S) (\d{1,9})$');

/// This name with the next number that makes it free: "Andantino 2" after "Andantino".
String freeName(String name, Set<String> taken) {
  final match = _numbered.firstMatch(name);
  final base = match?[1] ?? name;
  var number = int.parse(match?[2] ?? '1');
  String next;
  do {
    next = '$base ${++number}';
  } while (taken.contains(next));
  return next;
}
