import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/fine_provider.dart';
import '../../services/api_client.dart';

class MyFinesScreen extends StatefulWidget {
  const MyFinesScreen({super.key});
  @override
  State<MyFinesScreen> createState() => _MyFinesScreenState();
}

class _MyFinesScreenState extends State<MyFinesScreen> {
  final _plateController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _autoFetch());
  }

  void _autoFetch() {
    final auth = context.read<AuthProvider>();
    final provider = context.read<FineProvider>();
    if (provider.hasFetched) return;

    if (auth.isDriver) {
      final plate = auth.plateNumber ?? '';
      if (plate.isNotEmpty) {
        _plateController.text = plate;
        provider.fetchFines(plate);
      }
    }
  }

  @override
  void dispose() {
    _plateController.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    if (!_formKey.currentState!.validate()) return;
    final plate = _plateController.text.trim().toUpperCase();
    await context.read<FineProvider>().fetchFines(plate);
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final fineProvider = context.watch<FineProvider>();
    final auth = context.watch<AuthProvider>();
    final isDriver = auth.isDriver;

    return Container(
      color: colorScheme.surface,
      child: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // ── Search bar ────────────────────────────────────────────────
                Form(
                  key: _formKey,
                  child: Row(children: [
                    Expanded(
                      child: TextFormField(
                        controller: _plateController,
                        decoration: InputDecoration(
                          labelText: 'Plate Number',
                          hintText: 'e.g. AA12345',
                          prefixIcon: const Icon(Icons.search),
                          suffixIcon: isDriver && auth.plateNumber != null
                              ? const Tooltip(
                                  message: 'Showing fines for your registered plate',
                                  child: Icon(Icons.lock_outline, size: 18),
                                )
                              : null,
                        ),
                        textCapitalization: TextCapitalization.characters,
                        readOnly: isDriver && auth.plateNumber != null,
                        validator: (v) {
                          if (v == null || v.trim().isEmpty) {
                            return 'Enter a plate number';
                          }
                          if (v.trim().length > 20) return 'Too long';
                          return null;
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    FilledButton(
                      onPressed: fineProvider.isLoading ? null : _search,
                      child: fineProvider.isLoading
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                              ),
                            )
                          : const Text('Search'),
                    ),
                  ]),
                ),
                const SizedBox(height: 20),

                // ── Loading spinner ───────────────────────────────────────────
                if (fineProvider.isLoading)
                  const Expanded(
                    child: Center(child: CircularProgressIndicator()),
                  ),

                // ── Error banner ──────────────────────────────────────────────
                if (!fineProvider.isLoading && fineProvider.errorMessage != null)
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: colorScheme.errorContainer,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: colorScheme.error.withOpacity(0.3),
                        width: 1,
                      ),
                    ),
                    child: Row(children: [
                      Icon(Icons.error_outline, color: colorScheme.error),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          fineProvider.errorMessage!,
                          style: TextStyle(
                            color: colorScheme.onErrorContainer,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ]),
                  ),

                // ── Empty state ───────────────────────────────────────────────
                if (!fineProvider.isLoading &&
                    fineProvider.hasFetched &&
                    fineProvider.fines.isEmpty &&
                    fineProvider.errorMessage == null)
                  Expanded(
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.receipt_long_outlined,
                              size: 80, color: Colors.grey.shade400),
                          const SizedBox(height: 16),
                          Text(
                            'No fines recorded',
                            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'No traffic fines were found for this plate.',
                            style: TextStyle(
                              color: colorScheme.onSurfaceVariant,
                              fontSize: 14,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  ),

                // ── Prompt before first search ─────────────────────────────────
                if (!fineProvider.isLoading &&
                    !fineProvider.hasFetched &&
                    fineProvider.errorMessage == null)
                  Expanded(
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.search,
                              size: 72,
                              color: colorScheme.onSurfaceVariant.withOpacity(0.4)),
                          const SizedBox(height: 16),
                          Text(
                            isDriver
                                ? 'Loading your fines…'
                                : 'Enter a plate number and tap Search',
                            style: TextStyle(
                              color: colorScheme.onSurfaceVariant,
                              fontSize: 16,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  ),

                // ── Fine list ─────────────────────────────────────────────────
                if (!fineProvider.isLoading && fineProvider.fines.isNotEmpty)
                  Expanded(
                    child: ListView.builder(
                      itemCount: fineProvider.fines.length,
                      itemBuilder: (context, index) =>
                          _FineCard(fine: fineProvider.fines[index]),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ── Fine card ──────────────────────────────────────────────────────────────

class _FineCard extends StatefulWidget {
  final Fine fine;
  const _FineCard({required this.fine});
  @override
  State<_FineCard> createState() => _FineCardState();
}

class _FineCardState extends State<_FineCard> {
  bool _isPaying = false;
  String? _payError;

  Future<void> _pay() async {
    setState(() { _isPaying = true; _payError = null; });
    try {
      await context.read<FineProvider>().payFine(widget.fine.id);
    } on ApiException catch (e) {
      setState(() => _payError = e.message);
    } catch (_) {
      setState(() => _payError = 'Payment failed. Please try again.');
    } finally {
      setState(() => _isPaying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isPaid = widget.fine.paymentStatus == 'Paid';

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Fine #${widget.fine.id}',
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      widget.fine.violationType.replaceAll('_', ' '),
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: isPaid
                        ? const Color(0xFF66BB6A).withOpacity(0.15)
                        : const Color(0xFFFFA726).withOpacity(0.15),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: isPaid
                          ? const Color(0xFF66BB6A).withOpacity(0.5)
                          : const Color(0xFFFFA726).withOpacity(0.5),
                      width: 1,
                    ),
                  ),
                  child: Text(
                    widget.fine.paymentStatus,
                    style: TextStyle(
                      color: isPaid
                          ? const Color(0xFF2E7D32)
                          : const Color(0xFFE65100),
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Divider(color: colorScheme.outlineVariant),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Amount',
                      style: TextStyle(
                        color: colorScheme.onSurfaceVariant,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'ETB ${widget.fine.amountEtb.toStringAsFixed(2)}',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: colorScheme.error,
                      ),
                    ),
                  ],
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      'Plate',
                      style: TextStyle(
                        color: colorScheme.onSurfaceVariant,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      widget.fine.plateNumber,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'Issued: ${widget.fine.issuedAt}',
              style: TextStyle(
                color: colorScheme.onSurfaceVariant,
                fontSize: 12,
              ),
            ),
            if (_payError != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: colorScheme.errorContainer,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(Icons.error_outline, color: colorScheme.error, size: 16),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _payError!,
                        style: TextStyle(
                          color: colorScheme.onErrorContainer,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (!isPaid) ...[
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _isPaying ? null : _pay,
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF66BB6A),
                  ),
                  icon: _isPaying
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                          ))
                      : const Icon(Icons.payment),
                  label: const Text('Pay Fine'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
