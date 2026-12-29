import 'dart:convert';
import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter/foundation.dart';
import '../models/expense_model.dart';
import '../models/category_model.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'category_classifier_service.dart';
import 'local_store.dart';

class ReceiptOcrService {
  static const String _keyPref = 'gemini_api_key';

  /// 사용자가 설정에서 넣은 본인 키. 이 기기에만 저장되고 백업에는 담기지 않는다.
  static String _geminiApiKey = '';

  static bool get isConfigured => _geminiApiKey.isNotEmpty;

  static Future<void> loadApiKey() async {
    final prefs = await SharedPreferences.getInstance();
    _geminiApiKey = prefs.getString(_keyPref) ?? '';
  }

  static Future<void> saveApiKey(String key) async {
    final prefs = await SharedPreferences.getInstance();
    _geminiApiKey = key.trim();
    if (_geminiApiKey.isEmpty) {
      await prefs.remove(_keyPref);
    } else {
      await prefs.setString(_keyPref, _geminiApiKey);
    }
  }

  final ImagePicker _picker = ImagePicker();

  GenerativeModel get _model {
    if (!isConfigured) {
      throw const FormatException('설정에서 Gemini API 키를 먼저 넣어 주세요.');
    }
    return GenerativeModel(model: 'gemini-flash-latest', apiKey: _geminiApiKey);
  }

  /// 카메라로 영수증 촬영
  Future<XFile?> pickFromCamera() async {
    return await _picker.pickImage(
      source: ImageSource.camera,
      maxWidth: 1024, // OCR엔 1024px으로 충분, 전송 크기 ~4배 감소
      maxHeight: 1536,
      imageQuality: 80,
    );
  }

  /// 갤러리에서 영수증 선택
  Future<XFile?> pickFromGallery() async {
    return await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1024,
      maxHeight: 1536,
      imageQuality: 80,
    );
  }

  /// Gemini Vision API로 영수증 분석
  Future<Map<String, dynamic>> analyzeReceipt(Uint8List imageBytes) async {
    const prompt = '''이 영수증 이미지에서 다음 정보를 추출해서 반드시 JSON 형식으로만 응답해줘.
다른 텍스트는 절대 포함하지 마.
필드: store_name, date(YYYY-MM-DD), total_amount(숫자만), 
items(name/price/quantity 배열), category(식비/카페·간식/교통/쇼핑/생활/주거/통신/구독/의료/미용/문화/여행/교육/경조사·선물/기타 중 하나), 
payment_method(현금/카드/간편결제 중 하나)

예시 응답 형식:
{
  "store_name": "가게명",
  "date": "2024-01-15",
  "total_amount": 35000,
  "items": [
    {"name": "상품명", "price": 15000, "quantity": 1}
  ],
  "category": "식비",
  "payment_method": "카드"
}''';

    final content = Content.multi([
      TextPart(prompt),
      DataPart('image/jpeg', imageBytes),
    ]);

    final response = await _model.generateContent([content]);
    final text = response.text ?? '';

    if (text.isEmpty) {
      throw const FormatException('AI로부터 응답을 받지 못했습니다. 다시 시도해주세요.');
    }

    return _parseJson(text);
  }

  /// 토스/카카오페이/은행 앱 스크린샷 분석 (다중 항목 지원)
  Future<List<Map<String, dynamic>>> analyzeFinanceScreenshot(
    Uint8List imageBytes,
  ) async {
    const prompt = '''이 이미지는 토스, 카카오페이, 은행 앱 등의 금융 앱 화면 캡처입니다.
이미지에서 모든 거래 내역을 추출해서 반드시 JSON 배열 형식으로만 응답해줘.
다른 텍스트는 절대 포함하지 마.

각 거래 항목 필드:
- store_name: 가게명 또는 거래처명 (송금인/수취인 포함)
- date: 거래 날짜 (YYYY-MM-DD 형식, 연도가 없으면 올해 기준)
- time: 거래 시간 (HH:mm 형식, 없으면 빈 문자열)
- total_amount: 금액 (숫자만, 반드시 양수)
- type: "expense"(지출/출금/결제/송금) 또는 "income"(수입/입금/환불/충전)
- category: 식비/카페·간식/교통/쇼핑/생활/주거/통신/구독/의료/미용/문화/여행/교육/경조사·선물/수입/기타 중 하나
- payment_method: 카드/계좌이체/간편결제/현금 중 하나

수입/지출 판단 기준:
- "결제", "출금", "-", "사용", "송금됨" → type: "expense"  
- "입금", "+", "환불", "충전", "월급", "급여", "이자" → type: "income"

예시 응답 형식:
[
  {
    "store_name": "스타벅스",
    "date": "2024-04-01",
    "time": "09:30",
    "total_amount": 5400,
    "type": "expense",
    "category": "식비",
    "payment_method": "간편결제"
  },
  {
    "store_name": "급여",
    "date": "2024-04-01",
    "time": "09:00",
    "total_amount": 2800000,
    "type": "income",
    "category": "수입",
    "payment_method": "계좌이체"
  }
]

거래 내역이 전혀 없으면 빈 배열 []을 반환해줘.''';

    final content = Content.multi([
      TextPart(prompt),
      DataPart('image/jpeg', imageBytes),
    ]);

    final response = await _model.generateContent([content]);
    final text = response.text ?? '';

    if (text.isEmpty) {
      throw const FormatException('화면 분석 결과가 비어있습니다. 텍스트가 잘 보이는 화면인지 확인해주세요.');
    }

    try {
      String jsonStr = _cleanJsonString(text);
      final decoded = json.decode(jsonStr);
      if (decoded is List) {
        return decoded.cast<Map<String, dynamic>>();
      }
      return [];
    } catch (e) {
      debugPrint('Parsing error: $e\nOriginal Text: $text');
      throw FormatException('금융 내역 분석 결과를 읽을 수 없습니다: $e');
    }
  }

  /// 금융 앱 OCR 결과 목록 → ExpenseModel 목록으로 변환
  List<ExpenseModel> parseFinanceScreenshotToExpenses({
    required List<Map<String, dynamic>> ocrResults,
  }) {
    return ocrResults.map((ocrResult) {
      final storeName = ocrResult['store_name'] ?? '알 수 없음';
      final dateStr = ocrResult['date'] ?? '';
      final totalAmount = (ocrResult['total_amount'] ?? 0).toInt();
      final type = ocrResult['type'] ?? 'expense';
      final paymentMethod = ocrResult['payment_method'] ?? '카드';

      // 카테고리 분류
      final localCategory = CategoryClassifierService.classifyLocally(
        storeName: storeName,
      );
      final aiCategory = ExpenseCategory.fromString(
        ocrResult['category'] ?? '기타',
      );
      // 수입 거래가 지출 합계에 섞이지 않게 수입 카테고리로 맞춘다.
      final category = type == 'income'
          ? (localCategory != null && localCategory.isIncome
                ? localCategory
                : ExpenseCategory.incomeOther)
          : (localCategory ?? aiCategory);

      // 날짜 파싱
      DateTime date;
      try {
        date = DateTime.parse(dateStr);
      } catch (_) {
        date = DateTime.now();
      }

      return ExpenseModel(
        id: '',
        userId: kLocalUserId,
        storeName: storeName,
        date: date,
        totalAmount: totalAmount,
        items: [],
        category: category,
        paymentMethod: paymentMethod,
        type: type,
      );
    }).toList();
  }

  /// OCR 결과를 ExpenseModel로 변환 (영수증 단일)
  ExpenseModel parseToExpense({
    required Map<String, dynamic> ocrResult,
    String? receiptImageUrl,
  }) {
    final storeName = ocrResult['store_name'] ?? '알 수 없음';
    final dateStr = ocrResult['date'] ?? '';
    final totalAmount = (ocrResult['total_amount'] ?? 0).toInt();
    final items = (ocrResult['items'] as List<dynamic>? ?? [])
        .map(
          (item) => ExpenseItem(
            name: item['name'] ?? '',
            price: (item['price'] ?? 0).toInt(),
            quantity: (item['quantity'] ?? 1).toInt(),
          ),
        )
        .toList();
    final paymentMethod = ocrResult['payment_method'] ?? '카드';

    final localCategory = CategoryClassifierService.classifyLocally(
      storeName: storeName,
      itemNames: items.map((i) => i.name).toList(),
    );

    final category =
        localCategory ??
        ExpenseCategory.fromString(ocrResult['category'] ?? '기타');

    DateTime date;
    try {
      date = DateTime.parse(dateStr);
    } catch (_) {
      date = DateTime.now();
    }

    return ExpenseModel(
      id: '',
      userId: kLocalUserId,
      storeName: storeName,
      date: date,
      totalAmount: totalAmount,
      items: items,
      category: category,
      paymentMethod: paymentMethod,
      receiptImageUrl: receiptImageUrl,
    );
  }

  /// 영수증 분석. 사진은 기록 안에 data URL로 담아 이 기기에 저장한다.
  Future<ExpenseModel?> processReceipt({required XFile imageFile}) async {
    final imageBytes = await imageFile.readAsBytes();
    final ocrResult = await analyzeReceipt(imageBytes);
    return parseToExpense(
      ocrResult: ocrResult,
      receiptImageUrl: 'data:image/jpeg;base64,${base64Encode(imageBytes)}',
    );
  }

  /// 금융 앱 스크린샷 전체 파이프라인
  Future<List<ExpenseModel>> processFinanceScreenshot({
    required XFile imageFile,
  }) async {
    final imageBytes = await imageFile.readAsBytes();
    final ocrResults = await analyzeFinanceScreenshot(imageBytes);
    return parseFinanceScreenshotToExpenses(ocrResults: ocrResults);
  }

  // ───────────────── 내부 유틸 ─────────────────

  Map<String, dynamic> _parseJson(String text) {
    String jsonStr = _cleanJsonString(text);
    try {
      return json.decode(jsonStr) as Map<String, dynamic>;
    } catch (e) {
      throw FormatException('영수증 분석 결과를 파싱할 수 없습니다: $e');
    }
  }

  String _cleanJsonString(String text) {
    String jsonStr = text.trim();
    if (jsonStr.startsWith('```json')) {
      jsonStr = jsonStr.substring(7);
    } else if (jsonStr.startsWith('```')) {
      jsonStr = jsonStr.substring(3);
    }
    if (jsonStr.endsWith('```')) {
      jsonStr = jsonStr.substring(0, jsonStr.length - 3);
    }
    return jsonStr.trim();
  }
}
