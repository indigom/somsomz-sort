/// `0:45`, `12:03`, or `1:02:03` once it passes an hour.
String formatClearTime(int seconds) {
  String two(int value) => value.toString().padLeft(2, '0');
  final hours = seconds ~/ 3600;
  final minutes = seconds ~/ 60 % 60;
  final rest = two(seconds % 60);
  return hours > 0 ? '$hours:${two(minutes)}:$rest' : '$minutes:$rest';
}
