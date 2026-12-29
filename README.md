# MoneyNote

로그인 없이 쓰는 Flutter 가계부 PWA — https://tarrypotter.github.io/moneynote/

- 홈·내역·통계·노트 네 탭, 휴대폰부터 PC까지 화면 크기에 맞춘 배치, 다크 모드
- 빠른 입력(셈, 자주 쓰는 곳, 분류 짐작), 달력, 모든 달 찾기, 반복 내역, 한 달·분류별 예산
- 카드 승인 문자 붙여 넣어 적기(기기 안에서만 읽음)
- 체크리스트와 금액 합계가 되는 노트, 합계를 지출로 적기
- 한 달·한 해 통계, 엑셀용 CSV
- 기록은 이 기기(IndexedDB)에만 저장, 설정에서 JSON 백업·불러오기
- 영수증·뱅킹 캡처 스캔은 설정에 본인 Gemini API 키를 넣으면 동작 (키는 기기에만 저장)

## 배포

```sh
flutter test
flutter build web --release --base-href /moneynote/ --no-web-resources-cdn
```

`build/web` 내용을 `gh-pages` 브랜치에 올립니다.
