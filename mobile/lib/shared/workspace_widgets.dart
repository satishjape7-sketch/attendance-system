import 'package:flutter/material.dart';

const workspaceInk = Color(0xFF183D32);
const workspaceMuted = Color(0xFF6B7B73);
const workspaceBorder = Color(0xFFE2EAE5);

String nameInitials(String name) {
  final parts = name
      .trim()
      .split(RegExp(r'\s+'))
      .where((part) => part.isNotEmpty)
      .toList();
  return parts.isEmpty
      ? '?'
      : [parts.first, if (parts.length > 1) parts.last]
          .map((part) => part.characters.first)
          .join()
          .toUpperCase();
}

class WorkspaceCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  const WorkspaceCard(
      {super.key,
      required this.child,
      this.padding = const EdgeInsets.all(20)});
  @override
  Widget build(BuildContext context) => Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: workspaceBorder),
          boxShadow: const [
            BoxShadow(
                color: Color(0x040C3020), blurRadius: 16, offset: Offset(0, 5))
          ]),
      child: child);
}

class WorkspaceHeading extends StatelessWidget {
  final String eyebrow, title, subtitle;
  final Widget? action;
  const WorkspaceHeading(
      {super.key,
      required this.eyebrow,
      required this.title,
      required this.subtitle,
      this.action});
  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(eyebrow.toUpperCase(),
            style: const TextStyle(
                color: workspaceMuted,
                fontSize: 10,
                letterSpacing: 1.8,
                fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
              child: Text(title,
                  style: const TextStyle(
                      color: workspaceInk,
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.8))),
          if (action != null) ...[const SizedBox(width: 8), action!],
        ]),
        const SizedBox(height: 7),
        Text(subtitle,
            style: const TextStyle(
                color: workspaceMuted, fontSize: 13, height: 1.6)),
      ]);
}

class WorkspaceMetric extends StatelessWidget {
  final String label, value;
  final IconData icon;
  final Color color;
  const WorkspaceMetric(
      {super.key,
      required this.label,
      required this.value,
      required this.icon,
      this.color = workspaceInk});
  @override
  Widget build(BuildContext context) => WorkspaceCard(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
                color: color.withAlpha(16),
                borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, color: color, size: 19)),
        const SizedBox(height: 13),
        Text(value,
            style: TextStyle(
                color: color,
                fontSize: 27,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.7)),
        const SizedBox(height: 4),
        Text(label,
            style: const TextStyle(
                color: workspaceMuted,
                fontSize: 12,
                fontWeight: FontWeight.w500)),
      ]));
}

class WorkspaceEmpty extends StatelessWidget {
  final IconData icon;
  final String title, message;
  const WorkspaceEmpty(
      {super.key,
      required this.icon,
      required this.title,
      required this.message});
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 8),
      child: Center(
          child: Column(children: [
        Container(
            padding: const EdgeInsets.all(16),
            decoration: const BoxDecoration(
                color: Color(0xFFF0F5F1), shape: BoxShape.circle),
            child: Icon(icon, color: workspaceMuted, size: 27)),
        const SizedBox(height: 14),
        Text(title,
            textAlign: TextAlign.center,
            style: const TextStyle(
                color: workspaceInk,
                fontWeight: FontWeight.w700,
                fontSize: 15)),
        const SizedBox(height: 6),
        Text(message,
            textAlign: TextAlign.center,
            style: const TextStyle(
                color: workspaceMuted, fontSize: 12, height: 1.6)),
      ])));
}

class WorkspaceTag extends StatelessWidget {
  final String label;
  final Color color;
  const WorkspaceTag(this.label, {super.key, this.color = workspaceInk});
  @override
  Widget build(BuildContext context) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
          color: color.withAlpha(17), borderRadius: BorderRadius.circular(7)),
      child: Text(label,
          style: TextStyle(
              color: color, fontSize: 10, fontWeight: FontWeight.w700)));
}
