import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'api.dart';

class MobilScreen extends StatefulWidget {
  const MobilScreen({
    super.key,
    required this.api,
    required this.user,
    required this.isAdmin,
    required this.onRentalCreated,
  });

  final ApiClient api;
  final AppUser user;
  final bool isAdmin;
  final VoidCallback onRentalCreated;

  @override
  State<MobilScreen> createState() => _MobilScreenState();
}

class _MobilScreenState extends State<MobilScreen> {
  late Future<List<Car>> _carsFuture;
  final _searchController = TextEditingController();
  String _selectedFilter = 'Semua';

  @override
  void initState() {
    super.initState();
    _carsFuture = widget.api.getCars();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    setState(() => _carsFuture = widget.api.getCars());
    await _carsFuture;
  }

  Future<void> _book(Car car) async {
    final today = DateUtils.dateOnly(DateTime.now());
    final start = await showDatePicker(
      context: context,
      initialDate: today,
      firstDate: today,
      lastDate: DateTime(today.year + 5),
      helpText: 'Pilih tanggal mulai sewa',
    );
    if (start == null || !mounted) return;

    final startDay = DateUtils.dateOnly(start);
    final end = await showDatePicker(
      context: context,
      initialDate: startDay.add(const Duration(days: 1)),
      firstDate: startDay.add(const Duration(days: 1)),
      lastDate: DateTime(today.year + 5),
      helpText: 'Pilih tanggal kembali',
    );
    if (end == null || !mounted) return;

    final duration = DateUtils.dateOnly(end).difference(startDay).inDays;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Konfirmasi penyewaan'),
        content: Text(
          '${car.brand} ${car.name}\n'
          '${_formatDate(startDay)} - ${_formatDate(end)} ($duration hari)\n'
          'Total: ${formatRupiah(car.pricePerDay * duration)}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Pesan sekarang'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      await widget.api.createRental(
        carId: car.id,
        startDate: _dateForApi(startDay),
        endDate: _dateForApi(end),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Penyewaan dibuat. Buka riwayat untuk pembayaran.'),
        ),
      );
      await _reload();
      widget.onRentalCreated();
    } catch (error) {
      if (!mounted) return;
      _showMessage(error.toString());
    }
  }

  Future<void> _editCar([Car? car]) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _CarEditorSheet(api: widget.api, car: car),
    );
    if (saved == true && mounted) {
      await _reload();
      if (mounted) {
        _showMessage(car == null ? 'Mobil ditambahkan.' : 'Mobil diperbarui.');
      }
    }
  }

  Future<void> _deleteCar(Car car) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.delete_outline),
        title: const Text('Hapus mobil?'),
        content: Text(
          'Mobil ${car.brand} ${car.name} akan dihapus dari armada. '
          'Mobil yang memiliki riwayat sewa tidak bisa dihapus.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton.tonal(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await widget.api.deleteCar(car.id);
      if (!mounted) return;
      await _reload();
      if (mounted) _showMessage('Mobil berhasil dihapus.');
    } catch (error) {
      if (mounted) _showMessage(error.toString());
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  List<Car> _filterCars(List<Car> cars) {
    final search = _searchController.text.trim().toLowerCase();
    return cars.where((car) {
      final matchesSearch =
          search.isEmpty ||
          '${car.brand} ${car.name} ${car.plate}'.toLowerCase().contains(
            search,
          );
      final matchesFilter = switch (_selectedFilter) {
        'Tersedia' => car.status == 'tersedia',
        'Disewa' => car.status == 'disewa',
        'Perawatan' => car.status == 'perawatan',
        _ => true,
      };
      return matchesSearch && matchesFilter;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: widget.isAdmin
          ? FloatingActionButton.extended(
              onPressed: _editCar,
              icon: const Icon(Icons.add),
              label: const Text('Tambah mobil'),
            )
          : null,
      body: FutureBuilder<List<Car>>(
        future: _carsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return _MessageState(
              message: 'Gagal memuat daftar mobil.\n${snapshot.error}',
              actionLabel: 'Coba lagi',
              onPressed: _reload,
            );
          }

          final cars = snapshot.data ?? const <Car>[];
          final filteredCars = _filterCars(cars);
          return RefreshIndicator(
            onRefresh: _reload,
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                16,
                8,
                16,
                widget.isAdmin ? 104 : 24,
              ),
              children: [
                _WelcomeBanner(user: widget.user, isAdmin: widget.isAdmin),
                const SizedBox(height: 20),
                TextField(
                  controller: _searchController,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'Cari nama, merek, atau plat mobil',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _searchController.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Hapus pencarian',
                            onPressed: () {
                              _searchController.clear();
                              setState(() {});
                            },
                            icon: const Icon(Icons.close),
                          ),
                    filled: true,
                    fillColor: Theme.of(
                      context,
                    ).colorScheme.surfaceContainerLow,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(18),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final filter in const [
                        'Semua',
                        'Tersedia',
                        'Disewa',
                        'Perawatan',
                      ])
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(filter),
                            selected: _selectedFilter == filter,
                            onSelected: (_) {
                              setState(() => _selectedFilter = filter);
                            },
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        widget.isAdmin ? 'Armada kendaraan' : 'Mobil pilihan',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    Text(
                      '${filteredCars.length} mobil',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (filteredCars.isEmpty)
                  _EmptyCars(isAdmin: widget.isAdmin)
                else
                  for (final car in filteredCars)
                    _CarCard(
                      car: car,
                      isAdmin: widget.isAdmin,
                      onBook: () => _book(car),
                      onEdit: () => _editCar(car),
                      onDelete: () => _deleteCar(car),
                    ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _WelcomeBanner extends StatelessWidget {
  const _WelcomeBanner({required this.user, required this.isAdmin});

  final AppUser user;
  final bool isAdmin;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: SizedBox(
        height: 190,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Colors.teal.shade800, Colors.teal.shade500],
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                ),
              ),
              child: const Align(
                alignment: Alignment.centerRight,
                child: Padding(
                  padding: EdgeInsets.only(right: 20),
                  child: Icon(
                    Icons.directions_car_filled_outlined,
                    color: Colors.white24,
                    size: 112,
                  ),
                ),
              ),
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.black.withValues(alpha: 0.78),
                    Colors.black.withValues(alpha: 0.08),
                  ],
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    isAdmin
                        ? 'Dashboard admin'
                        : 'Halo, ${user.name.split(' ').first}!',
                    style: Theme.of(
                      context,
                    ).textTheme.titleMedium?.copyWith(color: Colors.white),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    isAdmin
                        ? 'Atur armada dan pantau penyewaan.'
                        : 'Temukan mobil yang pas untuk perjalananmu.',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      const Icon(
                        Icons.verified_user_outlined,
                        color: Colors.white,
                        size: 17,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        isAdmin
                            ? 'Kelola layanan Rental Mobil'
                            : 'Aman • Praktis • Terpercaya',
                        style: const TextStyle(color: Colors.white),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CarCard extends StatelessWidget {
  const _CarCard({
    required this.car,
    required this.isAdmin,
    required this.onBook,
    required this.onEdit,
    required this.onDelete,
  });

  final Car car;
  final bool isAdmin;
  final VoidCallback onBook;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final isAvailable = car.status == 'tersedia';

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Stack(
            alignment: Alignment.topLeft,
            children: [
              Container(
                height: 92,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Theme.of(context).colorScheme.primaryContainer,
                      Theme.of(context).colorScheme.surfaceContainerHighest,
                    ],
                  ),
                ),
                child: Center(
                  child: Icon(
                    Icons.directions_car_filled_outlined,
                    size: 54,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
              ),
              Positioned(
                top: 10,
                left: 10,
                child: _StatusPill(status: car.status),
              ),
              if (isAdmin)
                Positioned(
                  right: 8,
                  top: 5,
                  child: Material(
                    color: Colors.white.withValues(alpha: 0.95),
                    borderRadius: BorderRadius.circular(14),
                    child: Row(
                      children: [
                        IconButton(
                          tooltip: 'Edit mobil',
                          onPressed: onEdit,
                          icon: const Icon(Icons.edit_outlined),
                        ),
                        IconButton(
                          tooltip: 'Hapus mobil',
                          onPressed: onDelete,
                          color: Theme.of(context).colorScheme.error,
                          icon: const Icon(Icons.delete_outline),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${car.brand} ${car.name}',
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 14,
                  runSpacing: 6,
                  children: [
                    _CarDetail(icon: Icons.calendar_today, text: '${car.year}'),
                    if (car.plate.isNotEmpty)
                      _CarDetail(icon: Icons.pin_outlined, text: car.plate),
                  ],
                ),
                if (car.description.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    car.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            formatRupiah(car.pricePerDay),
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: Theme.of(context).colorScheme.primary,
                                ),
                          ),
                          Text(
                            'per hari',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    if (!isAdmin)
                      FilledButton.icon(
                        onPressed: isAvailable ? onBook : null,
                        icon: const Icon(Icons.key_outlined),
                        label: Text(
                          isAvailable ? 'Sewa mobil' : 'Tidak tersedia',
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CarEditorSheet extends StatefulWidget {
  const _CarEditorSheet({required this.api, this.car});

  final ApiClient api;
  final Car? car;

  @override
  State<_CarEditorSheet> createState() => _CarEditorSheetState();
}

class _CarEditorSheetState extends State<_CarEditorSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _brandController;
  late final TextEditingController _plateController;
  late final TextEditingController _yearController;
  late final TextEditingController _priceController;
  late final TextEditingController _descriptionController;
  String _status = 'tersedia';
  bool _isSaving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final car = widget.car;
    _nameController = TextEditingController(text: car?.name ?? '');
    _brandController = TextEditingController(text: car?.brand ?? '');
    _plateController = TextEditingController(text: car?.plate ?? '');
    _yearController = TextEditingController(
      text: car == null || car.year == 0 ? '' : car.year.toString(),
    );
    _priceController = TextEditingController(
      text: car == null ? '' : car.pricePerDay.toStringAsFixed(0),
    );
    _descriptionController = TextEditingController(
      text: car?.description ?? '',
    );
    _status = car?.status ?? 'tersedia';
  }

  @override
  void dispose() {
    _nameController.dispose();
    _brandController.dispose();
    _plateController.dispose();
    _yearController.dispose();
    _priceController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _isSaving = true;
      _error = null;
    });
    try {
      await widget.api.saveCar(
        carId: widget.car?.id,
        name: _nameController.text.trim(),
        brand: _brandController.text.trim(),
        plate: _plateController.text.trim(),
        year: int.parse(_yearController.text),
        pricePerDay: num.parse(_priceController.text),
        description: _descriptionController.text.trim(),
        status: _status,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FractionallySizedBox(
      heightFactor: 0.94,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          12,
          20,
          MediaQuery.viewInsetsOf(context).bottom + 20,
        ),
        child: Column(
          children: [
            Container(
              height: 4,
              width: 42,
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.outlineVariant,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: Text(
                    widget.car == null ? 'Tambah mobil' : 'Edit mobil',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            Expanded(
              child: Form(
                key: _formKey,
                child: ListView(
                  children: [
                    _formField(
                      _nameController,
                      'Nama mobil',
                      icon: Icons.directions_car_outlined,
                    ),
                    const SizedBox(height: 12),
                    _formField(
                      _brandController,
                      'Merek',
                      icon: Icons.sell_outlined,
                    ),
                    const SizedBox(height: 12),
                    _formField(
                      _plateController,
                      'Nomor polisi',
                      icon: Icons.pin_outlined,
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _formField(
                            _yearController,
                            'Tahun',
                            keyboardType: TextInputType.number,
                            formatters: [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(4),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _formField(
                            _priceController,
                            'Harga per hari',
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            formatters: [
                              FilteringTextInputFormatter.allow(
                                RegExp(r'[0-9.]'),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _descriptionController,
                      minLines: 2,
                      maxLines: 4,
                      decoration: const InputDecoration(
                        labelText: 'Deskripsi',
                        alignLabelWithHint: true,
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: _status,
                      decoration: const InputDecoration(labelText: 'Status'),
                      items: const [
                        DropdownMenuItem(
                          value: 'tersedia',
                          child: Text('Tersedia'),
                        ),
                        DropdownMenuItem(
                          value: 'disewa',
                          child: Text('Disewa'),
                        ),
                        DropdownMenuItem(
                          value: 'perawatan',
                          child: Text('Perawatan'),
                        ),
                      ],
                      onChanged: (value) {
                        if (value != null) setState(() => _status = value);
                      },
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        _error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _isSaving ? null : _save,
                icon: _isSaving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.save_outlined),
                label: Text(_isSaving ? 'Menyimpan...' : 'Simpan mobil'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _formField(
    TextEditingController controller,
    String label, {
    IconData? icon,
    TextInputType? keyboardType,
    List<TextInputFormatter>? formatters,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      inputFormatters: formatters,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: icon == null ? null : Icon(icon),
      ),
      validator: (value) {
        if (value == null || value.trim().isEmpty) return '$label wajib diisi';
        return null;
      },
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      'tersedia' => Colors.green.shade700,
      'disewa' => Colors.orange.shade900,
      _ => Colors.blueGrey.shade700,
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(30),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.circle, size: 8, color: color),
            const SizedBox(width: 6),
            Text(
              _statusLabel(status),
              style: TextStyle(
                color: color,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CarDetail extends StatelessWidget {
  const _CarDetail({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          icon,
          size: 15,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
        const SizedBox(width: 5),
        Text(text, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}

class _EmptyCars extends StatelessWidget {
  const _EmptyCars({required this.isAdmin});

  final bool isAdmin;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          const Icon(Icons.directions_car_outlined, size: 52),
          const SizedBox(height: 12),
          Text(
            isAdmin
                ? 'Armada masih kosong'
                : 'Mobil belum tersedia untuk pencarian ini',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          if (isAdmin)
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text(
                'Gunakan tombol “Tambah mobil” untuk mulai mengisi armada.',
              ),
            ),
        ],
      ),
    );
  }
}

class _MessageState extends StatelessWidget {
  const _MessageState({
    required this.message,
    required this.actionLabel,
    required this.onPressed,
  });

  final String message;
  final String actionLabel;
  final VoidCallback onPressed;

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
            OutlinedButton(onPressed: onPressed, child: Text(actionLabel)),
          ],
        ),
      ),
    );
  }
}

String _dateForApi(DateTime value) =>
    '${value.year.toString().padLeft(4, '0')}-'
    '${value.month.toString().padLeft(2, '0')}-'
    '${value.day.toString().padLeft(2, '0')}';

String _formatDate(DateTime value) =>
    '${value.day.toString().padLeft(2, '0')}/'
    '${value.month.toString().padLeft(2, '0')}/${value.year}';

String _statusLabel(String status) => switch (status) {
  'tersedia' => 'Tersedia',
  'disewa' => 'Sedang disewa',
  'perawatan' => 'Perawatan',
  _ => status,
};
