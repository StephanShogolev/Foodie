/// "4 min ago" for fresh orders, hours or days for older ones.
String placedAgo(DateTime created) {
  final age = DateTime.now().difference(created);
  if (age.inMinutes < 1) return 'just now';
  if (age.inHours < 1) return '${age.inMinutes} min ago';
  if (age.inDays < 1) return '${age.inHours} hr ago';
  return age.inDays == 1 ? 'yesterday' : '${age.inDays} days ago';
}
