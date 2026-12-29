import '../models/category_model.dart';

/// 로컬 키워드 매칭으로 카테고리 자동 분류
/// Gemini API 호출을 최소화하기 위해 1차로 로컬 매칭 시도
class CategoryClassifierService {
  // 카테고리별 키워드 맵
  static final Map<ExpenseCategory, List<String>> _keywords = {
    ExpenseCategory.cafe: [
      '스타벅스', '투썸', '이디야', '할리스', '커피빈', '메가커피', '메가엠지씨', '빽다방', '컴포즈', //
      '카페', '커피', '베이커리', '파리바게', '뚜레쥬르', '빵', '디저트', '아이스크림', '배스킨', '간식',
    ],
    ExpenseCategory.living: ['다이소', '노브랜드', '생활용품', '세탁', '빨래', '리빙', '이케아'],
    ExpenseCategory.telecom: [
      'SKT',
      'KT',
      'LG유플러스',
      'LGU+',
      'SK브로드밴드',
      '알뜰폰',
      '통신',
      '핸드폰',
      '휴대폰',
      '인터넷', //
    ],
    ExpenseCategory.subscription: [
      '넷플릭스', 'Netflix', '유튜브', 'YouTube', '디즈니', '웨이브', '티빙', '쿠팡플레이', '왓챠', //
      '스포티파이', '멜론', '지니뮤직', '와우 멤버십', 'iCloud', '구독',
    ],
    ExpenseCategory.beauty: ['미용실', '헤어', '네일', '이발', '바버'],
    ExpenseCategory.travel: [
      '항공',
      '호텔',
      '펜션',
      '모텔',
      '숙박',
      '여행',
      '에어비앤비',
      '야놀자',
      '여기어때',
    ],
    ExpenseCategory.gift: ['축의금', '부의금', '조의금', '선물', '꽃집', '경조사'],
    ExpenseCategory.food: [
      // 편의점
      'CU', 'GS25', 'GS리테일', '세븐일레븐', '이마트24', '미니스톱',
      // 마트
      '이마트', '홈플러스', '롯데마트', '하나로마트', '코스트코', '트레이더스',
      // 음식점
      '식당', '치킨', '피자', '버거', '맥도날드', 'KFC', '버거킹',
      '롯데리아', '서브웨이', '도미노', '파파존스', '교촌', 'BBQ',
      'bhc', '굽네', '네네', '또래오래',
      // 카페
      // 배달
      '배달의민족', '요기요', '쿠팡이츠', '배민',
      // 일반
      '음식', '밥', '반찬', '떡', '과일', '야채', '정육',
    ],
    ExpenseCategory.transport: [
      '주유소',
      'SK에너지',
      'GS칼텍스',
      '현대오일뱅크',
      'S-OIL',
      '에쓰오일',
      '버스',
      '지하철',
      '택시',
      '카카오택시',
      '카카오T',
      'T맵택시',
      '고속버스',
      'KTX',
      'SRT',
      '코레일',
      '톨게이트',
      '하이패스',
      '주차',
      '주차장',
      '타임즈',
      '모두의주차장',
      '대리운전',
    ],
    ExpenseCategory.shopping: [
      '의류',
      '옷',
      '신발',
      '가방',
      '무신사',
      '자라',
      'ZARA',
      'H&M',
      '유니클로',
      'ABC마트',
      '나이키',
      '아디다스',
      '쿠팡',
      '네이버쇼핑',
      '11번가',
      'G마켓',
      '옥션',
      '위메프',
      '티몬',
      '인터파크',
      '전자기기',
      '삼성',
      'LG',
      '애플',
      'Apple',
      '올리브영',
      '이니스프리',
      '아모레',
    ],
    ExpenseCategory.medical: [
      '병원',
      '의원',
      '클리닉',
      '치과',
      '안과',
      '피부과',
      '내과',
      '외과',
      '이비인후과',
      '정형외과',
      '산부인과',
      '소아과',
      '약국',
      '팜',
      '메디',
      '한의원',
      '한방',
    ],
    ExpenseCategory.culture: [
      '영화',
      'CGV',
      '메가박스',
      '롯데시네마',
      '서점',
      '교보문고',
      '영풍문고',
      '알라딘',
      '예스24',
      '게임',
      '넥슨',
      '넷마블',
      '카카오게임즈',
      '공연',
      '콘서트',
      '전시',
      '미술관',
      '박물관',
    ],
    ExpenseCategory.housing: [
      '관리비',
      '아파트',
      '관리사무소',
      '전기',
      '한국전력',
      'KEPCO',
      '가스',
      '도시가스',
      '지역난방',
      '수도',
      '상수도',
      '수도요금',
    ],
    ExpenseCategory.education: [
      '학원',
      '과외',
      '교습',
      '학습',
      '교재',
      '교과서',
      '참고서',
      '문제집',
      '클래스101',
      '패스트캠퍼스',
      '인프런',
      '유데미',
      'Udemy',
      '학교',
      '대학',
      '등록금',
      '수강료',
    ],
  };

  /// 가게명과 품목 기반으로 카테고리 분류
  /// 찾지 못하면 null 반환 -> Gemini API로 폴백
  static ExpenseCategory? classifyLocally({
    required String storeName,
    List<String>? itemNames,
  }) {
    final searchText = [storeName, ...?itemNames].join(' ').toLowerCase();

    // 각 카테고리의 키워드와 매칭
    int bestScore = 0;
    ExpenseCategory? bestCategory;

    for (final entry in _keywords.entries) {
      int score = 0;
      for (final keyword in entry.value) {
        if (searchText.contains(keyword.toLowerCase())) {
          score++;
        }
      }
      if (score > bestScore) {
        bestScore = score;
        bestCategory = entry.key;
      }
    }

    // 최소 1개 이상 매칭되어야 분류
    return bestScore > 0 ? bestCategory : null;
  }
}
