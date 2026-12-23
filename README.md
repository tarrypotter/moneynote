# MoneyNote

로그인 없이 쓰는 Flutter 가계부 PWA — https://tarrypotter.github.io/moneynote/

- 지출·수입, 노트, 월간 요약, 카테고리 통계, 다크 모드
- 기록은 이 기기(IndexedDB)에만 저장, 설정에서 JSON 백업·불러오기
- 영수증·뱅킹 캡처 스캔은 설정에 본인 Gemini API 키를 넣으면 동작 (키는 기기에만 저장)

## 배포

```sh
flutter test
flutter build web --release --base-href /moneynote/ --no-web-resources-cdn
```

`build/web` 내용을 `gh-pages` 브랜치에 올립니다.
