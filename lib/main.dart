import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

void main() {
  runApp(const ContactBookApp());
}

// ─── Model ───────────────────────────────────────────────────────────────────

class Contact {
  int id;
  String firstName;
  String lastName;
  String phone;
  String email;
  String company;
  String? imagePath;
  bool isFavourite;
  bool isBlocked;
  Color avatarColor;

  Contact({
    required this.id,
    required this.firstName,
    required this.lastName,
    required this.phone,
    this.email = '',
    this.company = '',
    this.imagePath,
    this.isFavourite = false,
    this.isBlocked = false,
    required this.avatarColor,
  });

  String get fullName => '$firstName $lastName'.trim();
  String get initials =>
      '${firstName.isNotEmpty ? firstName[0] : ''}${lastName.isNotEmpty ? lastName[0] : ''}'
          .toUpperCase();
}

// ─── App Root ─────────────────────────────────────────────────────────────────

class ContactBookApp extends StatelessWidget {
  const ContactBookApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Contacts',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF1A73E8),
          brightness: Brightness.light,
        ),
        useMaterial3: true,
        fontFamily: 'Roboto',
      ),
      initialRoute: '/',
      routes: {
        '/': (ctx) => const HomeScreen(),
        '/add': (ctx) => const AddEditContactScreen(),
      },
      onGenerateRoute: (settings) {
        if (settings.name == '/detail') {
          final contact = settings.arguments as Contact;
          return MaterialPageRoute(
            builder: (_) => ContactDetailScreen(contact: contact),
          );
        }
        if (settings.name == '/edit') {
          final contact = settings.arguments as Contact;
          return MaterialPageRoute(
            builder: (_) => AddEditContactScreen(contact: contact),
          );
        }
        return null;
      },
    );
  }
}

// ─── Contact Store (simple in-memory state) ───────────────────────────────────

class ContactStore extends ChangeNotifier {
  static final ContactStore _instance = ContactStore._internal();
  factory ContactStore() => _instance;
  ContactStore._internal();

  final List<Color> _palette = [
    const Color(0xFF1A73E8),
    const Color(0xFF34A853),
    const Color(0xFFEA4335),
    const Color(0xFFFF9800),
    const Color(0xFF9C27B0),
    const Color(0xFF00897B),
    const Color(0xFFE91E63),
    const Color(0xFF3949AB),
  ];
  int _colorIdx = 0;

  Color _nextColor() {
    final c = _palette[_colorIdx % _palette.length];
    _colorIdx++;
    return c;
  }

  int _nextId = 6;

  final List<Contact> _contacts = [
    Contact(id: 1, firstName: 'Alice', lastName: 'Johnson', phone: '+1 555 201 4400', email: 'alice@gmail.com', company: 'Google', isFavourite: true, avatarColor: const Color(0xFF1A73E8)),
    Contact(id: 2, firstName: 'Bob', lastName: 'Smith', phone: '+1 555 312 8810', email: 'bob@outlook.com', company: 'Microsoft', avatarColor: const Color(0xFF34A853)),
    Contact(id: 3, firstName: 'Carol', lastName: 'Williams', phone: '+44 20 7946 0958', email: 'carol@apple.com', company: 'Apple', isFavourite: true, avatarColor: const Color(0xFFEA4335)),
    Contact(id: 4, firstName: 'David', lastName: 'Brown', phone: '+1 555 490 2200', email: 'david@amazon.com', company: 'Amazon', isBlocked: true, avatarColor: const Color(0xFFFF9800)),
    Contact(id: 5, firstName: 'Eva', lastName: 'Martinez', phone: '+34 91 123 4567', email: 'eva@meta.com', company: 'Meta', avatarColor: const Color(0xFF9C27B0)),
  ];

  List<Contact> get all => List.unmodifiable(_contacts);

  List<Contact> get favourites => _contacts.where((c) => c.isFavourite).toList();

  List<Contact> get blocked => _contacts.where((c) => c.isBlocked).toList();

  List<Contact> search(String query) {
    if (query.isEmpty) return all;
    final q = query.toLowerCase();
    return _contacts
        .where((c) => c.fullName.toLowerCase().contains(q) || c.phone.contains(q))
        .toList();
  }

  void add(Contact contact) {
    contact.id = _nextId++;
    _contacts.add(contact);
    _contacts.sort((a, b) => a.fullName.compareTo(b.fullName));
    notifyListeners();
  }

  void update(Contact contact) {
    final idx = _contacts.indexWhere((c) => c.id == contact.id);
    if (idx != -1) {
      _contacts[idx] = contact;
      _contacts.sort((a, b) => a.fullName.compareTo(b.fullName));
      notifyListeners();
    }
  }

  void delete(int id) {
    _contacts.removeWhere((c) => c.id == id);
    notifyListeners();
  }

  void toggleFavourite(int id) {
    final c = _contacts.firstWhere((x) => x.id == id);
    c.isFavourite = !c.isFavourite;
    notifyListeners();
  }

  void toggleBlock(int id) {
    final c = _contacts.firstWhere((x) => x.id == id);
    c.isBlocked = !c.isBlocked;
    notifyListeners();
  }

  Color get nextColor => _nextColor();
}

// ─── Home Screen ──────────────────────────────────────────────────────────────

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _store = ContactStore();
  final _searchCtrl = TextEditingController();
  String _query = '';
  int _filterIdx = 0; // 0=All, 1=Favourites, 2=Blocked
  int _navIdx = 0; // Navigation bar index

  @override
  void initState() {
    super.initState();
    _store.addListener(_refresh);
  }

  @override
  void dispose() {
    _store.removeListener(_refresh);
    _searchCtrl.dispose();
    super.dispose();
  }

  void _refresh() => setState(() {});

  List<Contact> get _displayList {
    List<Contact> base;
    if (_filterIdx == 1) base = _store.favourites;
    else if (_filterIdx == 2) base = _store.blocked;
    else base = _store.all;

    if (_query.isNotEmpty) {
      final q = _query.toLowerCase();
      base = base
          .where((c) => c.fullName.toLowerCase().contains(q) || c.phone.contains(q))
          .toList();
    }
    return base;
  }

  Map<String, List<Contact>> get _grouped {
    final map = <String, List<Contact>>{};
    for (final c in _displayList) {
      final key = c.firstName.isNotEmpty ? c.firstName[0].toUpperCase() : '#';
      map.putIfAbsent(key, () => []).add(c);
    }
    return Map.fromEntries(map.entries.toList()..sort((a, b) => a.key.compareTo(b.key)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final grouped = _grouped;

    return Scaffold(
      backgroundColor: Colors.grey[50],
      body: _navIdx == 0
          ? _buildContactsView(context, theme, grouped)
          : _navIdx == 2
              ? const DialpadScreen()
              : Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        _navIdx == 1 ? Icons.access_time : Icons.voicemail,
                        size: 72,
                        color: Colors.grey,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _navIdx == 1 ? 'Recents' : 'Voicemail',
                        style: const TextStyle(
                            color: Colors.grey, fontSize: 18, fontWeight: FontWeight.w500),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Coming soon',
                        style: TextStyle(color: Colors.grey[500], fontSize: 14),
                      ),
                    ],
                  ),
                ),
      floatingActionButton: _navIdx == 0 ? FloatingActionButton(
        onPressed: () => Navigator.pushNamed(context, '/add'),
        backgroundColor: const Color(0xFF1A73E8),
        foregroundColor: Colors.white,
        child: const Icon(Icons.person_add),
      ) : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _navIdx,
        onDestinationSelected: (idx) => setState(() => _navIdx = idx),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.contacts), label: 'Contacts'),
          NavigationDestination(icon: Icon(Icons.access_time), label: 'Recents'),
          NavigationDestination(icon: Icon(Icons.dialpad), label: 'Keypad'),
          NavigationDestination(icon: Icon(Icons.voicemail), label: 'Voicemail'),
        ],
      ),
    );
  }

  Widget _buildContactsView(BuildContext context, ThemeData theme, Map<String, List<Contact>> grouped) {
    return NestedScrollView(
        headerSliverBuilder: (ctx, inner) => [
          SliverAppBar(
            expandedHeight: 120,
            floating: true,
            snap: true,
            pinned: true,
            backgroundColor: const Color(0xFF1A73E8),
            foregroundColor: Colors.white,
            title: const Text('Contacts', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w400, fontSize: 22)),
            actions: [
              IconButton(
                icon: const Icon(Icons.star_border, color: Colors.white),
                tooltip: 'Favourites',
                onPressed: () => setState(() => _filterIdx = 1),
              ),
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert, color: Colors.white),
                onSelected: (v) {
                  if (v == 'sort') {
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Sorted A–Z')));
                  }
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(value: 'sort', child: Text('Sort by name')),
                  const PopupMenuItem(value: 'import', child: Text('Import contacts')),
                ],
              ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: Container(color: const Color(0xFF1A73E8)),
            ),
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(56),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                child: SearchBar(
                  controller: _searchCtrl,
                  hintText: 'Search contacts…',
                  leading: const Icon(Icons.search, color: Colors.grey),
                  trailing: _query.isNotEmpty
                      ? [IconButton(icon: const Icon(Icons.clear), onPressed: () { _searchCtrl.clear(); setState(() => _query = ''); })]
                      : null,
                  onChanged: (v) => setState(() => _query = v),
                  backgroundColor: WidgetStateProperty.all(Colors.white),
                  elevation: WidgetStateProperty.all(2),
                ),
              ),
            ),
          ),
        ],
        body: Column(
          children: [
            // Filter chips
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Row(
                children: [
                  _chip('All', 0),
                  const SizedBox(width: 8),
                  _chip('⭐ Favourites', 1),
                  const SizedBox(width: 8),
                  _chip('🚫 Blocked', 2),
                ],
              ),
            ),
            Expanded(
              child: grouped.isEmpty
                  ? const Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.person_search, size: 72, color: Colors.grey),
                          SizedBox(height: 12),
                          Text('No contacts found', style: TextStyle(color: Colors.grey, fontSize: 16)),
                        ],
                      ),
                    )
                  : ListView.builder(
                      itemCount: grouped.length,
                      itemBuilder: (ctx, i) {
                        final letter = grouped.keys.elementAt(i);
                        final list = grouped[letter]!;
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 10, 16, 2),
                              child: Text(letter,
                                  style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: theme.colorScheme.primary)),
                            ),
                            ...list.map((c) => Dismissible(
                              key: ValueKey(c.id),
                              direction: DismissDirection.endToStart,
                              background: Container(
                                color: Colors.red.shade600,
                                alignment: Alignment.centerRight,
                                padding: const EdgeInsets.only(right: 20),
                                child: const Icon(Icons.delete, color: Colors.white, size: 28),
                              ),
                              onDismissed: (direction) {
                                _store.delete(c.id);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('${c.fullName} deleted'),
                                    action: SnackBarAction(label: 'Undo', onPressed: () {}),
                                  ),
                                );
                              },
                              child: _ContactTile(contact: c, store: _store),
                            )),
                          ],
                        );
                      },
                    ),
            ),
          ],
        ),
      );
  }

  Widget _chip(String label, int idx) {
    final active = _filterIdx == idx;
    return GestureDetector(
      onTap: () => setState(() => _filterIdx = idx),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: active ? const Color(0xFF1A73E8) : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: active ? const Color(0xFF1A73E8) : Colors.grey.shade300),
        ),
        child: Text(label,
            style: TextStyle(
                fontSize: 13,
                color: active ? Colors.white : Colors.grey[700],
                fontWeight: active ? FontWeight.w600 : FontWeight.normal)),
      ),
    );
  }
}

// ─── Contact List Tile ────────────────────────────────────────────────────────

class _ContactTile extends StatefulWidget {
  const _ContactTile({required this.contact, required this.store});
  final Contact contact;
  final ContactStore store;

  @override
  State<_ContactTile> createState() => _ContactTileState();
}

class _ContactTileState extends State<_ContactTile>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.98).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => _controller.forward(),
      onExit: (_) => _controller.reverse(),
      child: ScaleTransition(
        scale: _scaleAnimation,
        child: Material(
          color: Colors.transparent,
          child: ListTile(
            leading: _Avatar(contact: widget.contact, radius: 22),
            title: Row(
              children: [
                Flexible(
                    child: Text(widget.contact.fullName,
                        overflow: TextOverflow.ellipsis)),
                if (widget.contact.isFavourite) ...[
                  const SizedBox(width: 4),
                  const Icon(Icons.star, size: 14, color: Colors.amber),
                ],
              ],
            ),
            subtitle: Text(widget.contact.phone,
                style: const TextStyle(fontSize: 13)),
            trailing: widget.contact.isBlocked
                ? Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                        color: Colors.red.shade50,
                        borderRadius: BorderRadius.circular(10)),
                    child: Text('Blocked',
                        style: TextStyle(
                            fontSize: 11,
                            color: Colors.red.shade700,
                            fontWeight: FontWeight.w500)),
                  )
                : null,
            onTap: () => Navigator.pushNamed(context, '/detail',
                arguments: widget.contact),
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
          ),
        ),
      ),
    );
  }
}

// ─── Avatar Widget ────────────────────────────────────────────────────────────

class _Avatar extends StatelessWidget {
  const _Avatar({required this.contact, this.radius = 28});
  final Contact contact;
  final double radius;

  @override
  Widget build(BuildContext context) {
    if (contact.imagePath != null && contact.imagePath!.isNotEmpty) {
      return CircleAvatar(
        radius: radius,
        backgroundImage: FileImage(File(contact.imagePath!)),
      );
    }
    return CircleAvatar(
      radius: radius,
      backgroundColor: contact.avatarColor,
      child: Text(contact.initials,
          style: TextStyle(color: Colors.white, fontSize: radius * 0.6, fontWeight: FontWeight.w500)),
    );
  }
}

// ─── Contact Detail Screen ────────────────────────────────────────────────────

class ContactDetailScreen extends StatefulWidget {
  const ContactDetailScreen({super.key, required this.contact});
  final Contact contact;

  @override
  State<ContactDetailScreen> createState() => _ContactDetailScreenState();
}

class _ContactDetailScreenState extends State<ContactDetailScreen> {
  final _store = ContactStore();
  late Contact _c;

  @override
  void initState() {
    super.initState();
    _c = widget.contact;
    _store.addListener(_refresh);
  }

  @override
  void dispose() {
    _store.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() {
    final updated = _store.all.firstWhere((x) => x.id == _c.id, orElse: () => _c);
    setState(() => _c = updated);
  }

  Future<void> _launch(String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) await launchUrl(uri);
  }

  void _call() => _launch('tel:${_c.phone}');
  void _sms() => _launch('sms:${_c.phone}');
  void _shareContact() => Share.share('Contact: ${_c.fullName}\nPhone: ${_c.phone}\nEmail: ${_c.email}');
  void _shareLocation() {
    Share.share('My live location: https://maps.google.com/?q=YourLocationHere');
  }

  void _confirmDelete() {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete contact?'),
        content: Text('${_c.fullName} will be permanently removed.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          TextButton(
            onPressed: () {
              _store.delete(_c.id);
              Navigator.pop(context);
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Contact deleted')));
            },
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 220,
            pinned: true,
            backgroundColor: const Color(0xFF1A73E8),
            foregroundColor: Colors.white,
            actions: [
              IconButton(
                icon: const Icon(Icons.edit),
                onPressed: () => Navigator.pushNamed(context, '/edit', arguments: _c),
              ),
              IconButton(icon: const Icon(Icons.delete_outline), onPressed: _confirmDelete),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: Container(
                color: const Color(0xFF1A73E8),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const SizedBox(height: 60),
                    _Avatar(contact: _c, radius: 48),
                    const SizedBox(height: 12),
                    Text(_c.fullName,
                        style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w500)),
                    if (_c.company.isNotEmpty)
                      Text(_c.company,
                          style: const TextStyle(color: Colors.white70, fontSize: 14)),
                  ],
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Action buttons row
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _ActionBtn(icon: Icons.call, label: 'Call', color: Colors.green.shade50, iconColor: Colors.green, onTap: _call),
                      _ActionBtn(icon: Icons.message, label: 'Message', color: Colors.blue.shade50, iconColor: Colors.blue, onTap: _sms),
                      _ActionBtn(icon: Icons.videocam, label: 'Video', color: Colors.red.shade50, iconColor: Colors.red, onTap: () => ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Starting video call…')))),
                      _ActionBtn(icon: Icons.share, label: 'Share', color: Colors.orange.shade50, iconColor: Colors.orange, onTap: _shareContact),
                    ],
                  ),
                ),
                const Divider(height: 1),

                // Info rows
                _InfoTile(icon: Icons.phone, label: 'Mobile', value: _c.phone, valueColor: Colors.blue),
                if (_c.email.isNotEmpty)
                  _InfoTile(icon: Icons.email_outlined, label: 'Email', value: _c.email, valueColor: Colors.blue),
                if (_c.company.isNotEmpty)
                  _InfoTile(icon: Icons.business_outlined, label: 'Company', value: _c.company),

                const Divider(height: 1),
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 14, 16, 4),
                  child: Text('OPTIONS', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.grey, letterSpacing: 0.8)),
                ),

                // Options menu
                _MenuTile(
                  icon: _c.isFavourite ? Icons.star : Icons.star_border,
                  iconColor: Colors.amber,
                  label: _c.isFavourite ? 'Remove from favourites' : 'Add to favourites',
                  onTap: () { _store.toggleFavourite(_c.id); ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_c.isFavourite ? 'Added to favourites' : 'Removed from favourites'))); },
                ),
                _MenuTile(
                  icon: Icons.location_on_outlined,
                  iconColor: Colors.teal,
                  label: 'Share live location',
                  subtitle: 'Share your location with ${_c.firstName}',
                  onTap: _shareLocation,
                ),
                _MenuTile(
                  icon: _c.isBlocked ? Icons.check_circle_outline : Icons.block,
                  iconColor: _c.isBlocked ? Colors.green : Colors.red,
                  label: _c.isBlocked ? 'Unblock contact' : 'Block contact',
                  subtitle: _c.isBlocked ? 'Allow calls and messages' : 'Block calls and messages',
                  labelColor: _c.isBlocked ? Colors.green : Colors.red,
                  onTap: () {
                    _store.toggleBlock(_c.id);
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                        content: Text(_c.isBlocked ? 'Contact unblocked' : 'Contact blocked')));
                  },
                ),
                _MenuTile(
                  icon: Icons.delete_outline,
                  iconColor: Colors.red,
                  label: 'Delete contact',
                  labelColor: Colors.red,
                  onTap: _confirmDelete,
                ),
                const SizedBox(height: 40),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Reusable Detail Widgets ──────────────────────────────────────────────────

class _ActionBtn extends StatefulWidget {
  const _ActionBtn({
    required this.icon,
    required this.label,
    required this.color,
    required this.iconColor,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final Color color, iconColor;
  final VoidCallback onTap;

  @override
  State<_ActionBtn> createState() => _ActionBtnState();
}

class _ActionBtnState extends State<_ActionBtn> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.85).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => _controller.forward(),
      onTapUp: (_) {
        _controller.reverse();
        widget.onTap();
      },
      onTapCancel: () => _controller.reverse(),
      child: ScaleTransition(
        scale: _scaleAnimation,
        child: Column(
          children: [
            CircleAvatar(
              radius: 24,
              backgroundColor: widget.color,
              child: Icon(widget.icon, color: widget.iconColor, size: 22),
            ),
            const SizedBox(height: 6),
            Text(widget.label,
                style: const TextStyle(fontSize: 12, color: Colors.grey)),
          ],
        ),
      ),
    );
  }
}

class _InfoTile extends StatelessWidget {
  const _InfoTile({required this.icon, required this.label, required this.value, this.valueColor});
  final IconData icon;
  final String label, value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon, color: Colors.grey),
      title: Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey)),
      subtitle: Text(value, style: TextStyle(fontSize: 15, color: valueColor ?? Colors.black87)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 0),
    );
  }
}

class _MenuTile extends StatelessWidget {
  const _MenuTile({required this.icon, required this.label, required this.onTap, this.iconColor, this.subtitle, this.labelColor});
  final IconData icon;
  final String label;
  final String? subtitle;
  final Color? iconColor, labelColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon, color: iconColor ?? Colors.grey),
      title: Text(label, style: TextStyle(color: labelColor ?? Colors.black87)),
      subtitle: subtitle != null ? Text(subtitle!, style: const TextStyle(fontSize: 12)) : null,
      onTap: onTap,
    );
  }
}

// ─── Add / Edit Contact Screen ────────────────────────────────────────────────

class AddEditContactScreen extends StatefulWidget {
  const AddEditContactScreen({super.key, this.contact});
  final Contact? contact;

  @override
  State<AddEditContactScreen> createState() => _AddEditContactScreenState();
}

class _AddEditContactScreenState extends State<AddEditContactScreen> {
  final _store = ContactStore();
  final _formKey = GlobalKey<FormState>();
  final _fnCtrl = TextEditingController();
  final _lnCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _companyCtrl = TextEditingController();
  String? _imagePath;

  bool get _isEdit => widget.contact != null;

  @override
  void initState() {
    super.initState();
    if (_isEdit) {
      final c = widget.contact!;
      _fnCtrl.text = c.firstName;
      _lnCtrl.text = c.lastName;
      _phoneCtrl.text = c.phone;
      _emailCtrl.text = c.email;
      _companyCtrl.text = c.company;
      _imagePath = c.imagePath;
    }
  }

  @override
  void dispose() {
    _fnCtrl.dispose(); _lnCtrl.dispose(); _phoneCtrl.dispose();
    _emailCtrl.dispose(); _companyCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final result = await picker.pickImage(source: ImageSource.gallery, imageQuality: 85);
    if (result != null) setState(() => _imagePath = result.path);
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    if (_isEdit) {
      final c = widget.contact!;
      c.firstName = _fnCtrl.text.trim();
      c.lastName = _lnCtrl.text.trim();
      c.phone = _phoneCtrl.text.trim();
      c.email = _emailCtrl.text.trim();
      c.company = _companyCtrl.text.trim();
      c.imagePath = _imagePath;
      _store.update(c);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Contact updated')));
    } else {
      _store.add(Contact(
        id: 0,
        firstName: _fnCtrl.text.trim(),
        lastName: _lnCtrl.text.trim(),
        phone: _phoneCtrl.text.trim(),
        email: _emailCtrl.text.trim(),
        company: _companyCtrl.text.trim(),
        imagePath: _imagePath,
        avatarColor: _store.nextColor,
      ));
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Contact saved')));
    }
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF1A73E8),
        foregroundColor: Colors.white,
        title: Text(_isEdit ? 'Edit contact' : 'New contact',
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w400)),
        actions: [
          TextButton(
            onPressed: _save,
            child: const Text('Save', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 15)),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Avatar picker
            Center(
              child: GestureDetector(
                onTap: _pickImage,
                child: Stack(
                  children: [
                    CircleAvatar(
                      radius: 48,
                      backgroundColor: Colors.blue.shade100,
                      backgroundImage: _imagePath != null ? FileImage(File(_imagePath!)) : null,
                      child: _imagePath == null
                          ? const Icon(Icons.camera_alt, size: 36, color: Colors.blue)
                          : null,
                    ),
                    Positioned(
                      bottom: 0, right: 0,
                      child: CircleAvatar(
                        radius: 16,
                        backgroundColor: const Color(0xFF1A73E8),
                        child: const Icon(Icons.edit, size: 16, color: Colors.white),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 6),
            const Center(child: Text('Tap to add photo', style: TextStyle(color: Colors.grey, fontSize: 13))),
            const SizedBox(height: 20),

            _buildField(_fnCtrl, 'First name', Icons.person_outline, required: true),
            _buildField(_lnCtrl, 'Last name', Icons.person_outline),
            _buildField(_phoneCtrl, 'Phone number', Icons.phone_outlined, type: TextInputType.phone, required: true),
            _buildField(_emailCtrl, 'Email', Icons.email_outlined, type: TextInputType.emailAddress),
            _buildField(_companyCtrl, 'Company', Icons.business_outlined),

            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _save,
              icon: const Icon(Icons.save_outlined),
              label: Text(_isEdit ? 'Save changes' : 'Save contact'),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF1A73E8),
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
              ),
            ),

            if (_isEdit) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () {
                  _store.delete(widget.contact!.id);
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Contact deleted')));
                },
                icon: const Icon(Icons.delete_outline, color: Colors.red),
                label: const Text('Delete contact', style: TextStyle(color: Colors.red)),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Colors.red),
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                ),
              ),
            ],
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  Widget _buildField(TextEditingController ctrl, String label, IconData icon,
      {TextInputType type = TextInputType.text, bool required = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextFormField(
        controller: ctrl,
        keyboardType: type,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon, color: Colors.grey),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
          focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: Color(0xFF1A73E8), width: 2)),
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        ),
        validator: required
            ? (v) => (v == null || v.trim().isEmpty) ? 'Required' : null
            : null,
      ),
    );
  }
}

// ─── Dialpad Screen ──────────────────────────────────────────────────────────

class DialpadScreen extends StatefulWidget {
  const DialpadScreen({super.key});

  @override
  State<DialpadScreen> createState() => _DialpadScreenState();
}

class _DialpadScreenState extends State<DialpadScreen> {
  String _phoneNumber = '';

  void _addDigit(String digit) {
    setState(() {
      if (_phoneNumber.length < 20) {
        _phoneNumber += digit;
      }
    });
  }

  void _clear() {
    setState(() => _phoneNumber = '');
  }

  Future<void> _call() async {
    if (_phoneNumber.isEmpty) return;
    final uri = Uri.parse('tel:$_phoneNumber');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not launch dialer')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            // Display
            Container(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
              child: Column(
                children: [
                  const Text('Enter number',
                      style: TextStyle(fontSize: 14, color: Colors.grey)),
                  const SizedBox(height: 4),
                  Text(_phoneNumber,
                      style: const TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.w300,
                          letterSpacing: 2)),
                ],
              ),
            ),
            // Keypad
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: GridView.count(
                  crossAxisCount: 3,
                  crossAxisSpacing: 6,
                  mainAxisSpacing: 6,
                  childAspectRatio: 1.2,
                  children: [
                    ..._buildDialpadButton('1', ''),
                    ..._buildDialpadButton('2', 'ABC'),
                    ..._buildDialpadButton('3', 'DEF'),
                    ..._buildDialpadButton('4', 'GHI'),
                    ..._buildDialpadButton('5', 'JKL'),
                    ..._buildDialpadButton('6', 'MNO'),
                    ..._buildDialpadButton('7', 'PQRS'),
                    ..._buildDialpadButton('8', 'TUV'),
                    ..._buildDialpadButton('9', 'WXYZ'),
                    ..._buildDialpadButton('*', ''),
                    ..._buildDialpadButton('0', '+'),
                    ..._buildDialpadButton('#', ''),
                  ],
                ),
              ),
            ),
            // Action buttons
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
              child: Row(
                children: [
                  Expanded(
                    child: Material(
                      color: Colors.red,
                      borderRadius: BorderRadius.circular(10),
                      child: InkWell(
                        onTap: _clear,
                        borderRadius: BorderRadius.circular(10),
                        child: const Padding(
                          padding: EdgeInsets.symmetric(vertical: 10, horizontal: 8),
                          child: Icon(Icons.clear, color: Colors.white, size: 18),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Material(
                      color: Colors.green,
                      borderRadius: BorderRadius.circular(10),
                      child: InkWell(
                        onTap: _call,
                        borderRadius: BorderRadius.circular(10),
                        child: const Padding(
                          padding: EdgeInsets.symmetric(vertical: 10, horizontal: 8),
                          child: Icon(Icons.call, color: Colors.white, size: 18),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildDialpadButton(String digit, String letters) {
    return [
      Material(
        color: Colors.grey.shade100,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: () => _addDigit(digit),
          borderRadius: BorderRadius.circular(12),
          splashColor: Colors.blue.withOpacity(0.3),
          highlightColor: Colors.blue.withOpacity(0.1),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(digit,
                  style: const TextStyle(
                      fontSize: 20, fontWeight: FontWeight.w300)),
              if (letters.isNotEmpty)
                Text(letters,
                    style: TextStyle(
                        fontSize: 8,
                        color: Colors.grey.shade600,
                        letterSpacing: 1)),
            ],
          ),
        ),
      ),
    ];
  }
}