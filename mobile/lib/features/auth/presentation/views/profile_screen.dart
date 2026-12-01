import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/auth/auth_controller.dart';
import '../../../../../core/network/supabase_service.dart';
import '../../../../../core/theme/roastmate_colors.dart';
import '../../../../../core/widgets/roastmate_app_header.dart';
import '../../../profile/data/profile_repository.dart';
import '../../../profile/presentation/widgets/stats_section.dart';
import '../../../scan/data/scan_save_service.dart';

/// Layar profil (FR-10): akun, edit nama, statistik cloud, logout.
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  bool _syncing = false;
  String? _syncMessage;

  Future<void> _retryQueue() async {
    setState(() {
      _syncing = true;
      _syncMessage = null;
    });
    try {
      final service = await ref.read(scanSaveServiceProvider.future);
      final sent = await service.retryPending();
      if (!mounted) return;
      setState(
        () => _syncMessage = sent == 0
            ? 'Tidak ada antrean yang perlu dikirim.'
            : '$sent analisis berhasil dikirim ulang.',
      );
    } catch (_) {
      if (mounted) {
        setState(
          () => _syncMessage = 'Gagal mengirim ulang. Periksa koneksi internet.',
        );
      }
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  Future<void> _editName(String currentName) async {
    final controller = TextEditingController(text: currentName);
    final newName = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Edit nama'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 40,
          decoration: const InputDecoration(
            hintText: 'Nama tampilan',
            counterText: '',
          ),
          onSubmitted: (value) => Navigator.of(dialogContext).pop(value),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.of(dialogContext).pop(controller.text.trim()),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    if (newName == null || newName.isEmpty || newName == currentName) return;

    try {
      await ref
          .read(authControllerProvider.notifier)
          .updateDisplayName(newName);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Nama diperbarui.')));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Gagal menyimpan nama. Coba lagi.')),
        );
    }
  }

  Future<void> _logout() async {
    await ref.read(authControllerProvider.notifier).signOut();
    if (mounted) context.go('/home');
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider);

    return Scaffold(
      backgroundColor: RoastmateColors.background,
      appBar: RoastmateAppHeader(
        subtitle: 'Akun',
        // Profil dibuka lewat ikon pengaturan (push) → tombol kembali normal.
        // Fallback ke Beranda bila stack kosong (mis. navigasi programatik).
        leading: IconButton(
          tooltip: 'Kembali',
          icon: const Icon(
            Icons.arrow_back,
            color: RoastmateColors.primary,
          ),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go('/home'),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (auth.unavailable)
            const _InfoCard(
              title: 'Fitur akun nonaktif',
              body:
                  'Kredensial Supabase belum dikonfigurasi di .env. '
                  'Aplikasi tetap berfungsi offline seperti biasa.',
            )
          else if (!auth.loggedIn) ...[
            const _InfoCard(
              title: 'Belum masuk',
              body:
                  'Masuk agar riwayat analisis tersimpan di cloud '
                  'dan bisa dibuka di perangkat lain.',
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => context.push('/login'),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                backgroundColor: RoastmateColors.primary,
                foregroundColor: RoastmateColors.surface,
              ),
              child: const Text('Masuk'),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => context.push('/register'),
              child: const Text('Daftar akun baru'),
            ),
          ] else ...[
            _AccountCard(
              displayName: auth.displayName ?? auth.email ?? '-',
              email: auth.email ?? '-',
              onEditName: () =>
                  _editName(auth.displayName ?? auth.email ?? '-'),
            ),
            const SizedBox(height: 16),
            StatsSection(
              repository: ProfileRepository(
                () => ref.read(supabaseServiceProvider).client,
              ),
            ),
            FilledButton.icon(
              onPressed: _syncing ? null : _retryQueue,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                backgroundColor: RoastmateColors.primary,
                foregroundColor: RoastmateColors.surface,
              ),
              icon: _syncing
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.sync),
              label: const Text('Kirim ulang antrean'),
            ),
            if (_syncMessage != null) ...[
              const SizedBox(height: 12),
              Text(_syncMessage!),
            ],
            const SizedBox(height: 24),
            OutlinedButton.icon(
              onPressed: _logout,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                foregroundColor: RoastmateColors.statusError,
              ),
              icon: const Icon(Icons.logout),
              label: const Text('Keluar'),
            ),
          ],
          const SizedBox(height: 24),
          const Divider(),
          const SizedBox(height: 12),
          Text(
            'PANDUAN & BANTUAN',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: RoastmateColors.textSecondary,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
                ),
          ),
          const SizedBox(height: 8),
          Card(
            margin: EdgeInsets.zero,
            child: ListTile(
              leading: const Icon(
                Icons.menu_book_outlined,
                color: RoastmateColors.primary,
              ),
              title: const Text('Panduan Fitur (Onboarding)'),
              subtitle: const Text('Pelajari kembali 6 alur fitur utama RoastMate'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/onboarding'),
            ),
          ),
        ],
      ),
    );
  }
}

/// Kartu akun: avatar inisial, nama, email read-only.
class _AccountCard extends StatelessWidget {
  const _AccountCard({
    required this.displayName,
    required this.email,
    required this.onEditName,
  });

  final String displayName;
  final String email;
  final VoidCallback onEditName;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: RoastmateColors.surfaceContainer,
          child: Text(
            displayName.isNotEmpty ? displayName[0].toUpperCase() : '?',
            style: const TextStyle(
              color: RoastmateColors.primary,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        title: Text(displayName),
        subtitle: Row(
          children: [
            Flexible(
              child: Text(
                email,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 4),
            const Icon(
              Icons.lock_outline,
              size: 12,
              color: RoastmateColors.iconMuted,
            ),
          ],
        ),
        trailing: IconButton(
          tooltip: 'Edit nama',
          icon: const Icon(Icons.edit_outlined, size: 20),
          onPressed: onEditName,
        ),
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(body, style: Theme.of(context).textTheme.bodyMedium),
          ],
        ),
      ),
    );
  }
}
