import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import '../providers/expense_provider.dart';
import '../models/expense_model.dart';
import '../services/receipt_ocr_service.dart';
import '../services/message_parser.dart';
import '../widgets/ui.dart';
import 'add_expense_screen.dart';

class ReceiptScanScreen extends StatefulWidget {
  const ReceiptScanScreen({super.key});

  @override
  State<ReceiptScanScreen> createState() => _ReceiptScanScreenState();
}

class _ReceiptScanScreenState extends State<ReceiptScanScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  // 영수증 탭
  XFile? _selectedImage;
  Uint8List? _imageBytes;
  final _memoController = TextEditingController();

  // 토스·뱅킹 탭
  XFile? _financeImage;
  Uint8List? _financeImageBytes;
  List<bool> _selectedItems = [];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(() {
      // 탭 전환 시 각 탭의 스캔 결과 초기화
      if (!_tabController.indexIsChanging) {
        Provider.of<ExpenseProvider>(context, listen: false).clearScanResult();
        setState(() {
          _selectedImage = null;
          _imageBytes = null;
          _financeImage = null;
          _financeImageBytes = null;
          _selectedItems = [];
          _memoController.clear();
        });
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _memoController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('읽어서 적기'),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: '결제 문자'),
            Tab(text: '영수증'),
            Tab(text: '은행 캡처'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          const _MessageTab(),
          _ReceiptTab(
            selectedImage: _selectedImage,
            imageBytes: _imageBytes,
            memoController: _memoController,
            onImagePicked: (file, bytes) {
              setState(() {
                _selectedImage = file;
                _imageBytes = bytes;
              });
            },
            onReset: _resetReceiptTab,
          ),
          _FinanceScanTab(
            financeImage: _financeImage,
            financeImageBytes: _financeImageBytes,
            selectedItems: _selectedItems,
            onImagePicked: (file, bytes) {
              setState(() {
                _financeImage = file;
                _financeImageBytes = bytes;
                _selectedItems = [];
              });
            },
            onSelectedItemsChanged: (items) {
              setState(() => _selectedItems = items);
            },
            onReset: _resetFinanceTab,
          ),
        ],
      ),
    );
  }

  void _resetReceiptTab() {
    setState(() {
      _selectedImage = null;
      _imageBytes = null;
      _memoController.clear();
    });
    Provider.of<ExpenseProvider>(context, listen: false).clearScanResult();
  }

  void _resetFinanceTab() {
    setState(() {
      _financeImage = null;
      _financeImageBytes = null;
      _selectedItems = [];
    });
    Provider.of<ExpenseProvider>(context, listen: false).clearScanResult();
  }
}

// ═══════════════════════ 영수증 탭 ═══════════════════════

class _ReceiptTab extends StatelessWidget {
  final XFile? selectedImage;
  final Uint8List? imageBytes;
  final TextEditingController memoController;
  final void Function(XFile, Uint8List) onImagePicked;
  final VoidCallback onReset;

  const _ReceiptTab({
    required this.selectedImage,
    required this.imageBytes,
    required this.memoController,
    required this.onImagePicked,
    required this.onReset,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final formatter = NumberFormat('#,###', 'ko_KR');

    return Consumer<ExpenseProvider>(
      builder: (context, expense, _) {
        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: CenterBox(
            max: 640,
            child: Column(
              children: [
                // API Key 설정 확인 경고
                if (!ReceiptOcrService.isConfigured) ...[
                  _buildConfigWarning(theme),
                  const SizedBox(height: 16),
                ],

                // 이미지 선택 영역
                if (selectedImage == null && !expense.isScanning) ...[
                  const SizedBox(height: 32),
                  _buildImagePlaceholder(
                    theme,
                    '영수증 사진 고르기',
                    '가게, 금액, 산 것을 읽어요',
                  ),
                  const SizedBox(height: 20),
                  _buildPickButtons(context, expense),
                ],

                if (expense.isScanning) ...[
                  const SizedBox(height: 40),
                  _buildLoadingIndicator(theme, imageBytes, '영수증을 읽고 있어요'),
                ],

                if (expense.error != null && !expense.isScanning) ...[
                  const SizedBox(height: 16),
                  _buildErrorCard(theme, expense.error!),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: onReset,
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('다시 시도'),
                  ),
                ],

                if (expense.scannedExpense != null && !expense.isScanning) ...[
                  _buildReceiptResultCard(
                    expense.scannedExpense!,
                    theme,
                    formatter,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: memoController,
                    maxLines: 3,
                    decoration: InputDecoration(
                      labelText: '메모',
                      prefixIcon: const Icon(Icons.note_outlined),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      filled: true,
                      fillColor: theme.colorScheme.surfaceContainerHighest
                          .withValues(alpha: 0.3),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: onReset,
                          icon: const Icon(Icons.refresh_rounded),
                          label: const Text('다시 찍기'),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: FilledButton.icon(
                          onPressed: expense.isLoading
                              ? null
                              : () => _saveReceipt(context, expense),
                          icon: expense.isLoading
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.save_rounded),
                          label: Text(expense.isLoading ? '저장 중...' : '저장하기'),
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 40),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildPickButtons(BuildContext context, ExpenseProvider expense) {
    return Row(
      children: [
        Expanded(
          child: _ActionButton(
            icon: Icons.camera_alt_rounded,
            label: '카메라',
            onTap: () => _pickImage(context, ImageSource.camera, expense),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _ActionButton(
            icon: Icons.photo_library_rounded,
            label: '갤러리',
            onTap: () => _pickImage(context, ImageSource.gallery, expense),
          ),
        ),
      ],
    );
  }

  Future<void> _pickImage(
    BuildContext context,
    ImageSource source,
    ExpenseProvider expense,
  ) async {
    final picker = ImagePicker();
    final file = await picker.pickImage(
      source: source,
      maxWidth: 1920,
      maxHeight: 1920,
      imageQuality: 85,
    );
    if (file != null) {
      final bytes = await file.readAsBytes();
      onImagePicked(file, bytes);
      await expense.scanReceipt(imageFile: file);
    }
  }

  Future<void> _saveReceipt(
    BuildContext context,
    ExpenseProvider expense,
  ) async {
    if (expense.scannedExpense == null) return;
    final toSave = expense.scannedExpense!.copyWith(
      memo: memoController.text.isNotEmpty ? memoController.text : null,
    );
    await expense.addExpense(toSave);
    if (context.mounted && expense.error == null) {
      showToast(context, '지출을 저장했어요');
      onReset();
    }
  }

  Widget _buildReceiptResultCard(
    ExpenseModel expense,
    ThemeData theme,
    NumberFormat formatter,
  ) {
    return Column(
      children: [
        if (imageBytes != null)
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Image.memory(
              imageBytes!,
              height: 160,
              width: double.infinity,
              fit: BoxFit.cover,
            ),
          ),
        const SizedBox(height: 16),
        _ResultCard(
          children: [
            _InfoRow(label: '가게명', value: expense.storeName),
            _InfoRow(
              label: '날짜',
              value: DateFormat('yyyy.MM.dd').format(expense.date),
            ),
            _InfoRow(
              label: '총 금액',
              value: '${formatter.format(expense.totalAmount)}원',
              isHighlighted: true,
            ),
            _InfoRow(label: '카테고리', value: expense.category.label),
            _InfoRow(label: '결제수단', value: expense.paymentMethod),
            if (expense.items.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                '품목 (${expense.items.length}개)',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 6),
              ...expense.items.map(
                (item) => Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          '  ${item.name} ×${item.quantity}',
                          style: const TextStyle(fontSize: 13),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Text(
                        '${formatter.format(item.price)}원',
                        style: const TextStyle(fontSize: 13),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

// ═══════════════════════ 토스·뱅킹 탭 ═══════════════════════

class _FinanceScanTab extends StatelessWidget {
  final XFile? financeImage;
  final Uint8List? financeImageBytes;
  final List<bool> selectedItems;
  final void Function(XFile, Uint8List) onImagePicked;
  final void Function(List<bool>) onSelectedItemsChanged;
  final VoidCallback onReset;

  const _FinanceScanTab({
    required this.financeImage,
    required this.financeImageBytes,
    required this.selectedItems,
    required this.onImagePicked,
    required this.onSelectedItemsChanged,
    required this.onReset,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final formatter = NumberFormat('#,###', 'ko_KR');

    return Consumer<ExpenseProvider>(
      builder: (context, expense, _) {
        // 스캔 결과가 새로 들어오면 selectedItems 초기화
        final results = expense.scannedExpenses;
        List<bool> currentSelected = selectedItems;
        if (results.isNotEmpty && selectedItems.length != results.length) {
          currentSelected = List.filled(results.length, true);
          Future.microtask(() => onSelectedItemsChanged(currentSelected));
        }

        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: CenterBox(
            max: 640,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // API Key 설정 확인 경고
                if (!ReceiptOcrService.isConfigured) ...[
                  _buildConfigWarning(theme),
                  const SizedBox(height: 16),
                ],

                // 안내 배너
                if (financeImage == null && !expense.isScanning) ...[
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primaryContainer.withValues(
                        alpha: 0.5,
                      ),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.lightbulb_rounded,
                          color: theme.colorScheme.primary,
                          size: 20,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            '거래 내역 화면을 캡처해서 올리면 여러 건을 한 번에 적어요.',
                            style: TextStyle(
                              fontSize: 13,
                              color: theme.colorScheme.onPrimaryContainer,
                              height: 1.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  _buildImagePlaceholder(
                    theme,
                    '캡처한 화면 고르기',
                    '토스, 카카오페이, 은행 앱',
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: _ActionButton(
                          icon: Icons.camera_alt_rounded,
                          label: '카메라',
                          onTap: () => _pickFinanceImage(
                            context,
                            ImageSource.camera,
                            expense,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _ActionButton(
                          icon: Icons.photo_library_rounded,
                          label: '갤러리',
                          onTap: () => _pickFinanceImage(
                            context,
                            ImageSource.gallery,
                            expense,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],

                // 스캔 중
                if (expense.isScanning) ...[
                  const SizedBox(height: 40),
                  _buildLoadingIndicator(
                    theme,
                    financeImageBytes,
                    '거래 내역을 읽고 있어요',
                  ),
                ],

                // 에러
                if (expense.error != null && !expense.isScanning) ...[
                  const SizedBox(height: 16),
                  _buildErrorCard(theme, expense.error!),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: onReset,
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('다시 시도'),
                  ),
                ],

                // 분석 결과 - 다중 항목 목록
                if (results.isNotEmpty && !expense.isScanning) ...[
                  if (financeImageBytes != null) ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.memory(
                        financeImageBytes!,
                        height: 120,
                        width: double.infinity,
                        fit: BoxFit.cover,
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  Row(
                    children: [
                      Icon(
                        Icons.check_circle_rounded,
                        color: theme.colorScheme.primary,
                        size: 18,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '${results.length}건을 찾았어요',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                      const Spacer(),
                      TextButton(
                        onPressed: () {
                          final allSelected = currentSelected.every((s) => s);
                          onSelectedItemsChanged(
                            List.filled(results.length, !allSelected),
                          );
                        },
                        child: Text(
                          currentSelected.every((s) => s) ? '전체 해제' : '전체 선택',
                          style: const TextStyle(fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ...List.generate(results.length, (index) {
                    final item = results[index];
                    final isSelected = index < currentSelected.length
                        ? currentSelected[index]
                        : true;
                    final isIncome = item.type == 'income';

                    return _FinanceItemCard(
                      item: item,
                      isSelected: isSelected,
                      formatter: formatter,
                      onToggle: (val) {
                        final updated = List<bool>.from(currentSelected);
                        if (index < updated.length) {
                          updated[index] = val ?? true;
                        }
                        onSelectedItemsChanged(updated);
                      },
                      isIncome: isIncome,
                    );
                  }),
                  const SizedBox(height: 20),
                  // 저장 버튼
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: expense.isLoading
                          ? null
                          : () => _saveSelectedItems(
                              context,
                              expense,
                              results,
                              currentSelected,
                            ),
                      icon: expense.isLoading
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.save_rounded),
                      label: Text(
                        expense.isLoading
                            ? '저장 중...'
                            : '선택 항목 저장 (${currentSelected.where((s) => s).length}건)',
                      ),
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: onReset,
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('다시 선택'),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                ],

                // 결과 없음
                if (results.isEmpty &&
                    !expense.isScanning &&
                    expense.error == null &&
                    financeImage != null) ...[
                  const SizedBox(height: 32),
                  Center(
                    child: Column(
                      children: [
                        Icon(
                          Icons.search_off_rounded,
                          size: 48,
                          color: theme.colorScheme.outline,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          '거래 내역을 찾을 수 없어요',
                          style: TextStyle(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          onPressed: onReset,
                          icon: const Icon(Icons.refresh_rounded),
                          label: const Text('다시 시도'),
                        ),
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: 40),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _pickFinanceImage(
    BuildContext context,
    ImageSource source,
    ExpenseProvider expense,
  ) async {
    final picker = ImagePicker();
    final file = await picker.pickImage(
      source: source,
      maxWidth: 1920,
      maxHeight: 2560,
      imageQuality: 90,
    );
    if (file != null) {
      final bytes = await file.readAsBytes();
      onImagePicked(file, bytes);
      await expense.scanFinanceScreenshot(imageFile: file);
    }
  }

  Future<void> _saveSelectedItems(
    BuildContext context,
    ExpenseProvider expense,
    List<ExpenseModel> results,
    List<bool> selected,
  ) async {
    final toSave = <ExpenseModel>[];
    for (int i = 0; i < results.length && i < selected.length; i++) {
      if (selected[i]) toSave.add(results[i]);
    }
    if (toSave.isEmpty) return;

    final savedCount = await expense.addMultipleExpenses(toSave);
    if (context.mounted && expense.error == null) {
      showToast(context, '$savedCount건을 저장했어요');
      onReset();
    }
  }
}

// ═══════════════════════ 금융 항목 카드 ═══════════════════════

class _FinanceItemCard extends StatelessWidget {
  final ExpenseModel item;
  final bool isSelected;
  final NumberFormat formatter;
  final void Function(bool?) onToggle;
  final bool isIncome;

  const _FinanceItemCard({
    required this.item,
    required this.isSelected,
    required this.formatter,
    required this.onToggle,
    required this.isIncome,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = isIncome ? incomeColor(context) : theme.colorScheme.onSurface;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        decoration: BoxDecoration(
          color: isSelected
              ? theme.colorScheme.surfaceContainerLowest
              : theme.colorScheme.surfaceContainerHighest.withValues(
                  alpha: 0.3,
                ),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected
                ? (isIncome
                      ? incomeColor(context).withValues(alpha: 0.5)
                      : theme.colorScheme.primary.withValues(alpha: 0.3))
                : theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
          ),
        ),
        child: CheckboxListTile(
          value: isSelected,
          onChanged: onToggle,
          controlAffinity: ListTileControlAffinity.leading,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 4,
          ),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  isIncome ? '수입' : '지출',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: color,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  item.storeName,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Row(
              children: [
                Text(
                  item.category.label,
                  style: TextStyle(
                    fontSize: 13,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  DateFormat('MM.dd').format(item.date),
                  style: TextStyle(
                    fontSize: 13,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          secondary: Text(
            '${isIncome ? '+' : '-'}${formatter.format(item.totalAmount)}원',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 15,
              color: color,
            ),
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════ 공용 위젯 ═══════════════════════

Widget _buildConfigWarning(ThemeData theme) {
  final scheme = theme.colorScheme;
  return Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: scheme.tertiaryContainer.withValues(alpha: 0.5),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.key_rounded, color: scheme.onSurfaceVariant, size: 22),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '사진을 읽으려면 Gemini API 키가 필요해요',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                  color: scheme.onSurface,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '설정의 \'사진 읽기 키\'에 넣어 주세요. 결제 문자는 키 없이 읽어요.',
                style: TextStyle(
                  fontSize: 13,
                  height: 1.5,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

Widget _buildImagePlaceholder(ThemeData theme, String title, String subtitle) {
  return Container(
    width: double.infinity,
    height: 220,
    decoration: BoxDecoration(
      color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: theme.colorScheme.outlineVariant),
    ),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(
          Icons.add_photo_alternate_rounded,
          size: 56,
          color: theme.colorScheme.primary.withValues(alpha: 0.5),
        ),
        const SizedBox(height: 14),
        Text(
          title,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          subtitle,
          style: TextStyle(fontSize: 13, color: theme.colorScheme.outline),
        ),
      ],
    ),
  );
}

Widget _buildLoadingIndicator(
  ThemeData theme,
  Uint8List? imageBytes,
  String message,
) {
  return Column(
    children: [
      if (imageBytes != null)
        ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Image.memory(
            imageBytes,
            height: 180,
            width: double.infinity,
            fit: BoxFit.cover,
          ),
        ),
      const SizedBox(height: 28),
      SizedBox(
        width: 56,
        height: 56,
        child: CircularProgressIndicator(
          strokeWidth: 3,
          color: theme.colorScheme.primary,
        ),
      ),
      const SizedBox(height: 16),
      Text(
        '잠시만요',
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: theme.colorScheme.primary,
        ),
      ),
      const SizedBox(height: 6),
      Text(
        message,
        style: TextStyle(
          fontSize: 13,
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    ],
  );
}

Widget _buildErrorCard(ThemeData theme, String error) {
  return Container(
    width: double.infinity,
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: theme.colorScheme.errorContainer,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Column(
      children: [
        Icon(Icons.error_outline, color: theme.colorScheme.error, size: 28),
        const SizedBox(height: 8),
        Text(
          error,
          style: TextStyle(color: theme.colorScheme.onErrorContainer),
          textAlign: TextAlign.center,
        ),
      ],
    ),
  );
}

// ═══════════════════════ 작은 위젯들 ═══════════════════════

class _ResultCard extends StatelessWidget {
  final List<Widget> children;
  const _ResultCard({required this.children});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: theme.colorScheme.primary.withValues(alpha: 0.3),
        ),
        boxShadow: [
          BoxShadow(
            color: theme.colorScheme.primary.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.check_circle_rounded,
                color: Theme.of(context).colorScheme.primary,
                size: 18,
              ),
              const SizedBox(width: 6),
              Text(
                '다 읽었어요',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
            ],
          ),
          const Divider(height: 20),
          ...children,
        ],
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _ActionButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.primaryContainer,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 20),
          child: Column(
            children: [
              Icon(icon, size: 30, color: theme.colorScheme.primary),
              const SizedBox(height: 8),
              Text(
                label,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: theme.colorScheme.onPrimaryContainer,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  final bool isHighlighted;

  const _InfoRow({
    required this.label,
    required this.value,
    this.isHighlighted = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 13,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: 16),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(
                fontSize: isHighlighted ? 16 : 14,
                fontWeight: isHighlighted ? FontWeight.w800 : FontWeight.w500,
                color: isHighlighted
                    ? theme.colorScheme.primary
                    : theme.colorScheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════ 결제 문자 탭 ═══════════════════════

class _MessageTab extends StatefulWidget {
  const _MessageTab();
  @override
  State<_MessageTab> createState() => _MessageTabState();
}

class _MessageTabState extends State<_MessageTab> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _paste() async {
    final d = await Clipboard.getData(Clipboard.kTextPlain);
    if (!mounted) return;
    if ((d?.text ?? '').isEmpty) {
      return showToast(context, '붙여 넣을 글이 없어요');
    }
    setState(() => _text.text = d!.text!);
  }

  void _read() {
    final m = parseMessage(_text.text);
    if (m == null) return showToast(context, '금액을 찾지 못했어요', error: true);
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => AddExpenseScreen(
          initialIsIncome: m.income,
          name: m.name,
          amount: m.amount,
          date: m.date,
          payment: m.payment,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.all(20),
    child: CenterBox(
      max: 560,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _text,
            minLines: 6,
            maxLines: 10,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              hintText: '카드 승인 문자나 은행 알림을 그대로 붙여 넣어 주세요',
              hintMaxLines: 3,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: FilledButton.tonal(
                  onPressed: _paste,
                  child: const Text('붙여 넣기'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton(
                  onPressed: _text.text.trim().isEmpty ? null : _read,
                  child: const Text('읽기'),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}
