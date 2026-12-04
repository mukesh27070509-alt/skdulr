import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

const M = ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
const W = ['Sun','Mon','Tue','Wed','Thu','Fri','Sat'];
String p2(int n) => n.toString().padLeft(2, '0');
String ds(DateTime d) => '${d.year}-${p2(d.month)}-${p2(d.day)}';
String fmt(String t) {
  final p = t.split(':'); final h = int.parse(p[0]);
  return '${h % 12 == 0 ? 12 : h % 12}:${p[1]} ${h < 12 ? 'AM' : 'PM'}';
}

class Task {
  String id, title, date; String? time; bool done;
  Task(this.id, this.title, this.date, this.time, this.done);
  Map<String, dynamic> toJson() => {'id': id, 'title': title, 'date': date, 'time': time, 'done': done};
  factory Task.fromJson(Map<String, dynamic> j) => Task(j['id'], j['title'], j['date'], j['time'], j['done'] == true);
}

class Store extends ChangeNotifier {
  List<Task> tasks = []; ThemeMode mode = ThemeMode.system; SharedPreferences? p;
  Future<void> load() async {
    p = await SharedPreferences.getInstance();
    final raw = p!.getString('tasks');
    if (raw != null) tasks = (jsonDecode(raw) as List).map((e) => Task.fromJson(Map<String, dynamic>.from(e))).toList();
    mode = ThemeMode.values[p!.getInt('mode') ?? 0];
    notifyListeners();
  }
  void save() { p?.setString('tasks', jsonEncode(tasks.map((t) => t.toJson()).toList())); notifyListeners(); }
  void setMode(ThemeMode m) { mode = m; p?.setInt('mode', m.index); notifyListeners(); }
  List<Task> day(DateTime d) => tasks.where((t) => t.date == ds(d)).toList()..sort((a, b) => (a.time ?? '99').compareTo(b.time ?? '99'));
}

void main() => runApp(const App());

class App extends StatefulWidget { const App({super.key}); @override State<App> createState() => _AppState(); }
class _AppState extends State<App> {
  final s = Store();
  @override void initState() { super.initState(); s.load(); }
  @override Widget build(BuildContext context) => ListenableBuilder(
    listenable: s,
    builder: (_, __) => MaterialApp(
      title: 'skdulr', debugShowCheckedModeBanner: false, themeMode: s.mode,
      theme: ThemeData(useMaterial3: true, colorSchemeSeed: const Color(0xFF0A84FF)),
      darkTheme: ThemeData(useMaterial3: true, brightness: Brightness.dark, colorSchemeSeed: const Color(0xFF0A84FF)),
      home: Home(s),
    ),
  );
}

class Home extends StatefulWidget { final Store s; const Home(this.s, {super.key}); @override State<Home> createState() => _HomeState(); }
class _HomeState extends State<Home> {
  Store get s => widget.s;
  int tab = 0; DateTime sel = DateTime.now();

  void shift(int n) => setState(() => sel = tab == 2 ? DateTime(sel.year, sel.month + n, 1) : DateTime(sel.year, sel.month, sel.day + 7 * n));
  void edit(Task? t, [String? time]) => showModalBottomSheet(context: context, isScrollControlled: true, builder: (_) => Editor(s, t, sel, time));
  void settings() => showModalBottomSheet(context: context, builder: (_) => ListenableBuilder(listenable: s, builder: (_, __) => Padding(
    padding: const EdgeInsets.all(20),
    child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Appearance', style: Theme.of(context).textTheme.titleMedium), const SizedBox(height: 12),
      SegmentedButton<ThemeMode>(
        segments: const [ButtonSegment(value: ThemeMode.system, label: Text('System')), ButtonSegment(value: ThemeMode.dark, label: Text('Dark')), ButtonSegment(value: ThemeMode.light, label: Text('Light'))],
        selected: {s.mode}, onSelectionChanged: (v) => s.setMode(v.first)),
    ]))));

  Widget tile(Task t) => ListTile(
    leading: Checkbox(value: t.done, shape: const CircleBorder(), onChanged: (_) { t.done = !t.done; s.save(); }),
    title: Text(t.title, style: t.done ? const TextStyle(decoration: TextDecoration.lineThrough) : null),
    subtitle: t.time == null ? null : Text(fmt(t.time!)), onTap: () => edit(t));

  Widget hdr() => Row(children: [
    IconButton(icon: const Icon(Icons.chevron_left), onPressed: () => shift(-1)),
    Expanded(child: Center(child: Text('${M[sel.month - 1]} ${sel.year}', style: Theme.of(context).textTheme.titleMedium))),
    IconButton(icon: const Icon(Icons.chevron_right), onPressed: () => shift(1))]);

  Widget dayBtn(DateTime d, {bool wd = true}) {
    final on = ds(d) == ds(sel), td = ds(d) == ds(DateTime.now()), has = s.day(d).isNotEmpty, cs = Theme.of(context).colorScheme;
    return Expanded(child: InkWell(borderRadius: BorderRadius.circular(20), onTap: () => setState(() => sel = d),
      child: Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Column(children: [
        if (wd) Text(W[d.weekday % 7], style: const TextStyle(fontSize: 12)),
        CircleAvatar(radius: 17, backgroundColor: on ? cs.primary : Colors.transparent,
          child: Text('${d.day}', style: TextStyle(color: on ? cs.onPrimary : (td ? cs.primary : null), fontWeight: td ? FontWeight.bold : null))),
        Icon(Icons.circle, size: 5, color: has ? cs.outline : Colors.transparent)]))));
  }

  Widget strip() => Row(children: [for (var i = 0; i < 7; i++) dayBtn(DateTime(sel.year, sel.month, sel.day - sel.weekday % 7 + i))]);

  Widget agenda() { final a = s.day(sel); return ListView(children: [hdr(), strip(), const Divider(),
    if (a.isEmpty) const Padding(padding: EdgeInsets.all(32), child: Center(child: Text('Nothing planned. Tap + to add a task.'))),
    for (final t in a) tile(t), const SizedBox(height: 80)]); }

  Widget dayPlan() {
    final a = s.day(sel), now = DateTime.now(), cs = Theme.of(context).colorScheme;
    return ListView(children: [hdr(), strip(), const Divider(),
      for (final t in a.where((t) => t.time == null)) tile(t),
      for (var h = 0; h < 24; h++) InkWell(onTap: () => edit(null, '${p2(h)}:00'), child: Container(
        constraints: const BoxConstraints(minHeight: 56),
        decoration: BoxDecoration(border: Border(top: BorderSide(color: cs.outlineVariant))),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 72, child: Padding(padding: const EdgeInsets.only(left: 16, top: 14), child: Text(fmt('$h:00'),
            style: TextStyle(fontSize: 12, color: ds(sel) == ds(now) && h == now.hour ? cs.primary : cs.outline, fontWeight: ds(sel) == ds(now) && h == now.hour ? FontWeight.bold : null)))),
          Expanded(child: Column(children: [for (final t in a.where((t) => t.time != null && int.parse(t.time!.split(':')[0]) == h)) tile(t)]))]))),
      const SizedBox(height: 80)]);
  }

  Widget month() {
    final lead = DateTime(sel.year, sel.month, 1).weekday % 7, n = DateTime(sel.year, sel.month + 1, 0).day;
    final cells = <Widget>[for (var i = 0; i < lead; i++) const Expanded(child: SizedBox()), for (var i = 1; i <= n; i++) dayBtn(DateTime(sel.year, sel.month, i), wd: false)];
    while (cells.length % 7 != 0) cells.add(const Expanded(child: SizedBox()));
    return ListView(children: [hdr(), Row(children: [for (final w in W) Expanded(child: Center(child: Text(w[0])))]),
      for (var i = 0; i < cells.length; i += 7) Row(children: cells.sublist(i, i + 7)), const Divider(),
      for (final t in s.day(sel)) tile(t), const SizedBox(height: 80)]);
  }

  Widget wg(Widget c, {double? size}) => Container(width: size, height: size, padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(borderRadius: BorderRadius.circular(26), gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF0A84FF), Color(0xFF5E5CE6), Color(0xFFBF5AF2)])),
    child: DefaultTextStyle(style: const TextStyle(color: Colors.white), child: c));

  Widget homeScreen() {
    final now = DateTime.now(), a = s.day(now), open = a.where((t) => !t.done).toList();
    Widget head() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(M[now.month - 1].toUpperCase(), style: const TextStyle(fontWeight: FontWeight.bold, letterSpacing: 2, fontSize: 12)),
      Text('${now.day}', style: const TextStyle(fontSize: 44, fontWeight: FontWeight.bold, height: 1.05)),
      Text(W[now.weekday % 7])]);
    final count = Text(open.isEmpty ? (a.isEmpty ? 'Free day' : 'All done') : '${open.length} to do');
    Widget list(int k) => Column(children: [
      if (a.isEmpty) const Align(alignment: Alignment.centerLeft, child: Text('Nothing planned today')),
      for (final t in a.take(k)) InkWell(onTap: () { t.done = !t.done; s.save(); }, child: Padding(padding: const EdgeInsets.symmetric(vertical: 5), child: Row(children: [
        Icon(t.done ? Icons.check_circle : Icons.circle_outlined, size: 20, color: Colors.white), const SizedBox(width: 8),
        Expanded(child: Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(decoration: t.done ? TextDecoration.lineThrough : null))),
        Text(t.time == null ? '' : fmt(t.time!), style: const TextStyle(fontSize: 12))]))),
      if (a.length > k) Align(alignment: Alignment.centerLeft, child: Text('+${a.length - k} more'))]);
    final side = (MediaQuery.of(context).size.width - 44) / 2;
    return ListView(padding: const EdgeInsets.all(16), children: [
      Row(children: [Container(width: 84, height: 84, padding: const EdgeInsets.all(8), decoration: BoxDecoration(borderRadius: BorderRadius.circular(19), gradient: const LinearGradient(colors: [Color(0xFF0A84FF), Color(0xFF5E5CE6), Color(0xFFFF375F)])),
          child: DefaultTextStyle(style: const TextStyle(color: Colors.white), child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text(M[now.month - 1].toUpperCase(), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 2)),
            Text('${now.day}', style: const TextStyle(fontSize: 34, fontWeight: FontWeight.bold, height: 1)),
            Text(W[now.weekday % 7].toUpperCase(), style: const TextStyle(fontSize: 10))]))),
        const SizedBox(width: 14), const Expanded(child: Text('App icon preview. Shows today\u2019s date; the real launcher icon is a fixed image.'))]),
      const SizedBox(height: 20), const Text('Small widgets'), const SizedBox(height: 8),
      Row(children: [
        wg(Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [head(), count]), size: side), const SizedBox(width: 12),
        wg(Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          const Text('NEXT UP', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, letterSpacing: 2)),
          Text(open.isEmpty ? 'Nothing left today' : open.first.title, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          Text(open.isNotEmpty && open.first.time != null ? fmt(open.first.time!) : '')]), size: side)]),
      const SizedBox(height: 20), const Text('Medium widget'), const SizedBox(height: 8),
      wg(Row(crossAxisAlignment: CrossAxisAlignment.start, children: [SizedBox(width: 100, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [head(), count])), Expanded(child: list(3))])),
      const SizedBox(height: 20), const Text('Large widget'), const SizedBox(height: 8),
      wg(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [head(), count, const SizedBox(height: 8), list(7)])),
      const SizedBox(height: 80)]);
  }

  @override Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(['Agenda', 'Day plan', 'Month', 'Home screen'][tab]), actions: [
      IconButton(icon: const Icon(Icons.today), onPressed: () => setState(() => sel = DateTime.now())),
      IconButton(icon: const Icon(Icons.settings), onPressed: settings)]),
    body: [agenda, dayPlan, month, homeScreen][tab](),
    floatingActionButton: FloatingActionButton(onPressed: () => edit(null), child: const Icon(Icons.add)),
    bottomNavigationBar: NavigationBar(selectedIndex: tab, onDestinationSelected: (i) => setState(() => tab = i), destinations: const [
      NavigationDestination(icon: Icon(Icons.view_agenda_outlined), label: 'Agenda'),
      NavigationDestination(icon: Icon(Icons.schedule), label: 'Day plan'),
      NavigationDestination(icon: Icon(Icons.calendar_month), label: 'Month'),
      NavigationDestination(icon: Icon(Icons.widgets_outlined), label: 'Home')]));
}

class Editor extends StatefulWidget {
  final Store s; final Task? t; final DateTime d; final String? time;
  const Editor(this.s, this.t, this.d, this.time, {super.key});
  @override State<Editor> createState() => _EditorState();
}
class _EditorState extends State<Editor> {
  late final c = TextEditingController(text: widget.t?.title ?? '');
  late DateTime d = widget.t != null ? DateTime.parse(widget.t!.date) : widget.d;
  late String? time = widget.t != null ? widget.t!.time : widget.time;

  void save() {
    final title = c.text.trim(); if (title.isEmpty) return;
    final t = widget.t;
    if (t != null) { t.title = title; t.date = ds(d); t.time = time; }
    else { widget.s.tasks.add(Task(DateTime.now().microsecondsSinceEpoch.toString(), title, ds(d), time, false)); }
    widget.s.save(); Navigator.pop(context);
  }

  @override Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      TextField(controller: c, autofocus: true, decoration: const InputDecoration(hintText: 'Task name')),
      ListTile(title: const Text('Date'), trailing: Text('${d.day} ${M[d.month - 1]} ${d.year}'), onTap: () async {
        final r = await showDatePicker(context: context, initialDate: d, firstDate: DateTime(2020), lastDate: DateTime(2100));
        if (r != null) setState(() => d = r); }),
      ListTile(title: const Text('Time'), trailing: Text(time == null ? 'None' : fmt(time!)), onTap: () async {
        final r = await showTimePicker(context: context, initialTime: TimeOfDay.now());
        if (r != null) setState(() => time = '${p2(r.hour)}:${p2(r.minute)}'); }),
      Row(children: [
        if (widget.t != null) TextButton(onPressed: () { widget.s.tasks.remove(widget.t); widget.s.save(); Navigator.pop(context); },
          child: const Text('Delete', style: TextStyle(color: Colors.red))),
        const Spacer(), FilledButton(onPressed: save, child: const Text('Save'))])]));
}
