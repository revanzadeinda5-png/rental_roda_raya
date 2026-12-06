import 'package:flutter/material.dart';
import 'api.dart';

class PenyewaanScreen extends StatefulWidget {
  const PenyewaanScreen({
    super.key,
    required this.api,
    required this.isAdmin,
    required this.isSelected,
  });

  final ApiClient api;
  final bool isAdmin;
  final bool isSelected;

  @override
  State<PenyewaanScreen> createState() => _PenyewaanScreenState();
}

class _PenyewaanScreenState extends State<PenyewaanScreen> {
  late Future<List<Rental>> _rentalsFuture;
  final Set<int> _busyRentals = {};

  @override
  void initState() {
    super.initState();
    _rentalsFuture = widget.api.getRentals();
  }

  @override
  void didUpdateWidget(covariant PenyewaanScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isSelected && !oldWidget.isSelected) _reload();
  }

  Future<void> _reload() async {
    setState(() => _rentalsFuture = widget.api.getRentals());
    await _rentalsFuture;
  }

  Future<void> _changeRentalStatus(Rental rental, String status) async {
    await _performAdminAction(
      rental,
      () => widget.api.updateRentalStatus(rental.id, status),
      'Status penyewaan diubah menjadi ${_statusLabel(status)}.',
    );
  }

  Future<void> _verifyPayment(Rental rental, String status) async {
    await _performAdminAction(
      rental,
      () => widget.api.verifyPayment(rental.id, status),
      status == 'lunas'
          ? 'Pembayaran berhasil diverifikasi.'
          : 'Pembayaran ditolak.',
    );
  }

  Future<void> _performAdminAction(
    Rental rental,
    Future<void> Function() action,
    String successMessage,
  ) async {
    setState(() => _busyRentals.add(rental.id));
    try {
      await action();
      if (!mounted) return;
      _showMessage(successMessage);
      await _reload();
    } catch (error) {
      if (mounted) _showMessage(error.toString());
    } finally {
      if (mounted) setState(() => _busyRentals.remove(rental.id));
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Rental>>(
      future: _rentalsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return _RentalMessage(
            message: 'Gagal memuat riwayat penyewaan.\n${snapshot.error}',
            onRetry: _reload,
          );
        }
        final rentals = snapshot.data ?? const <Rental>[];
        return RefreshIndicator(
          onRefresh: _reload,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (widget.isAdmin) ...[
                _AdminRentalOverview(rentals: rentals),
                const SizedBox(height: 18),
              ] else ...[
                Text(
                  'Semua pesanan dan pembayaranmu tersimpan di sini.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 14),
              ],
              if (rentals.isEmpty)
                _EmptyRentals(isAdmin: widget.isAdmin)
              else
                for (final rental in rentals)
                  _RentalCard(
                    rental: rental,
                    isAdmin: widget.isAdmin,
                    isBusy: _busyRentals.contains(rental.id),
                    onChangeStatus: (status) =>
                        _changeRentalStatus(rental, status),
                    onVerifyPayment: (status) => _verifyPayment(rental, status),
                  ),
            ],
          ),
        );
      },
    );
  }
}

class _AdminRentalOverview extends StatelessWidget {
  const _AdminRentalOverview({required this.rentals});

  final List<Rental> rentals;

  @override
  Widget build(BuildContext context) {
    final needsApproval = rentals.where((r) => r.status == 'menunggu').length;
    final needsPaymentReview = rentals
        .where((r) => r.paymentStatus == 'menunggu_verifikasi')
        .length;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          colors: [Colors.teal.shade700, Colors.teal.shade900],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Ringkasan transaksi',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              _OverviewNumber(
                number: rentals.length.toString(),
                label: 'Total sewa',
              ),
              _OverviewNumber(
                number: needsApproval.toString(),
                label: 'Perlu disetujui',
              ),
              _OverviewNumber(
                number: needsPaymentReview.toString(),
                label: 'Bukti bayar',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _OverviewNumber extends StatelessWidget {
  const _OverviewNumber({required this.number, required this.label});

  final String number;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            number,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(label, style: const TextStyle(color: Colors.white70)),
        ],
      ),
    );
  }
}

class _RentalCard extends StatelessWidget {
  const _RentalCard({
    required this.rental,
    required this.isAdmin,
    required this.isBusy,
    required this.onChangeStatus,
    required this.onVerifyPayment,
  });

  final Rental rental;
  final bool isAdmin;
  final bool isBusy;
  final ValueChanged<String> onChangeStatus;
  final ValueChanged<String> onVerifyPayment;

  @override
  Widget build(BuildContext context) {
    final nextRentalStatuses = _nextRentalStatuses(rental);

    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${rental.brand} ${rental.carName}',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                if (isAdmin)
                  Text(
                    '#${rental.id}',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(Icons.calendar_month_outlined, size: 17),
                const SizedBox(width: 6),
                Expanded(
                  child: Text('${rental.startDate}  –  ${rental.endDate}'),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${rental.duration} hari • ${formatRupiah(rental.totalPrice)}',
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _StatusChip(
                  label: _statusLabel(rental.status),
                  status: rental.status,
                ),
                _StatusChip(
                  label: _statusLabel(rental.paymentStatus),
                  status: rental.paymentStatus,
                ),
              ],
            ),
            if (isBusy) ...[
              const SizedBox(height: 12),
              const LinearProgressIndicator(),
            ],
            if (isAdmin && rental.paymentStatus == 'menunggu_verifikasi') ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: isBusy
                          ? null
                          : () => onVerifyPayment('ditolak'),
                      child: const Text('Tolak bukti'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: isBusy ? null : () => onVerifyPayment('lunas'),
                      icon: const Icon(Icons.verified_outlined),
                      label: const Text('Verifikasi lunas'),
                    ),
                  ),
                ],
              ),
            ],
            if (isAdmin && nextRentalStatuses.isNotEmpty)
              Align(
                alignment: Alignment.centerRight,
                child: PopupMenuButton<String>(
                  enabled: !isBusy,
                  onSelected: onChangeStatus,
                  itemBuilder: (context) => [
                    for (final status in nextRentalStatuses)
                      PopupMenuItem(
                        value: status,
                        child: Text('Ubah menjadi ${_statusLabel(status)}'),
                      ),
                  ],
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: const [
                        Icon(Icons.sync_alt),
                        SizedBox(width: 8),
                        Text('Ubah status sewa'),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.label, required this.status});

  final String label;
  final String status;

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      'lunas' ||
      'disetujui' ||
      'berlangsung' ||
      'selesai' => Colors.green.shade700,
      'ditolak' => Colors.red.shade700,
      _ => Colors.orange.shade700,
    };
    return Chip(
      avatar: Icon(Icons.circle, size: 9, color: color),
      label: Text(label),
      visualDensity: VisualDensity.compact,
      side: BorderSide(color: color.withValues(alpha: 0.25)),
      backgroundColor: color.withValues(alpha: 0.08),
    );
  }
}

class _EmptyRentals extends StatelessWidget {
  const _EmptyRentals({required this.isAdmin});

  final bool isAdmin;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          const Icon(Icons.receipt_long_outlined, size: 52),
          const SizedBox(height: 12),
          Text(
            isAdmin
                ? 'Belum ada transaksi penyewaan.'
                : 'Belum ada riwayat penyewaan.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 6),
          Text(
            isAdmin
                ? 'Transaksi baru akan muncul setelah pelanggan memesan mobil.'
                : 'Pilih mobil di beranda untuk memulai penyewaan.',
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _RentalMessage extends StatelessWidget {
  const _RentalMessage({required this.message, required this.onRetry});

  final String message;
  final Future<void> Function() onRetry;
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_outlined, size: 48),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            OutlinedButton(onPressed: onRetry, child: const Text('Coba lagi')),
          ],
        ),
      ),
    );
  }
}

List<String> _nextRentalStatuses(Rental rental) {
  if (rental.status == 'menunggu') return ['disetujui', 'ditolak'];
  if (rental.status == 'disetujui') {
    return rental.paymentStatus == 'lunas'
        ? ['berlangsung', 'ditolak']
        : ['ditolak'];
  }
  if (rental.status == 'berlangsung' && rental.paymentStatus == 'lunas') {
    return ['selesai'];
  }
  return [];
}

String _statusLabel(String status) {
  return switch (status) {
    'menunggu_verifikasi' => 'Menunggu verifikasi',
    'belum_bayar' => 'Belum bayar',
    'disetujui' => 'Disetujui',
    'berlangsung' => 'Berlangsung',
    'menunggu' => 'Menunggu',
    'ditolak' => 'Ditolak',
    'lunas' => 'Lunas',
    'selesai' => 'Selesai',
    _ => status,
  };
}
