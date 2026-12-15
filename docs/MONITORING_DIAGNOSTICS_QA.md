# 정기 측정 진단 검증 기록

2026-12-15 맥미니의 분리된 feature/monitoring-diagnostics-20261215 작업본에서 확인했다. 기준은 공식 main 44e09f803646205f54271f765237787ff966c759이다. 연관된 다른 기능 브랜치를 합치지 않았다. 사용법과 개인정보 범위는 [정기 측정 및 동기화 진단](MONITORING_DIAGNOSTICS.md)에 정리했다.

## 로컬에서 재검증하기

Flutter 3.50.1과 저장소에서 고정한 종속성을 사용했다. file 7.0.1을 동일 버전의 직접 의존성으로 선언해 로컬과 메모리 파일 시스템을 같은 경로로 검증한다.

```sh
TZ=Asia/Seoul flutter test --no-pub -j 1 --dart-define=PICNIQUE_RENDER=true test/ring_diagnostics_test.dart test/rwfit_vital_sleep_refresh_test.dart
TZ=Asia/Seoul flutter test --no-pub -j 2
dart analyze lib test
flutter build ios --debug --no-codesign --no-pub
gradle --offline -p android :app:processDebugMainManifest :app:compileDebugKotlin --max-workers=2
```

- 표적 16개와 서울 시간대 전체 246개 통과. 중복 집계하지 않는다.
- UTC 전체 시도에서는 243개 통과, 기존 달력 3개 실패. 당시 UTC 08시대에 오늘 09시 표본을 생성한 뒤 현재 시각까지만 조회했다. 공식 기준을 별도로 추출해 같은 UTC 시각에 vital_date_picker_test.dart를 실행했고 같은 세 지표가 220행에서 동일하게 실패했다. 해당 달력이나 시간 필터는 수정하지 않았다.
- Dart 분석 오류 0개. 기존 미사용 import 경고 1개(test/rwfit_measurement_sync_wait_test.dart 14행), 안내 77개.
- iPhoneOS Debug 서명 없는 Runner 빌드 성공. rwfit_ble는 CocoaPods로 빌드되며 Flutter에서 Swift Package Manager 미지원 안내가 나온다.
- Android Kotlin 컴파일과 최종 매니페스트 병합 성공. 비공개 FileProvider와 캐시 하위 공유 전용 경로를 확인했다.
- 설정의 앱 진입점부터 OFF → ON → 날짜 상세 → 로그 보내기 → 취소 및 재확인 → 모의 공유까지 실행했다. 계정이나 외부 메일을 이용하지 않았다. 320 논리 픽셀, 200% 상세 화면 확인을 포함했다. 핵심 설정과 내보내기 안내는 11개 언어다. 상세의 개발용 필드와 이벤트는 한국어 이외의 언어에서는 일부 영어를 사용한다.
- 90분 차이의 유효 심박 시각 2개와 무효 항목 1개를 전달하고 같은 자료를 반복했다. 원본 중복 1회와 기존 행 중복 2개를 구분하며 실제 저장된 행은 2개였다. 산소포화도 빈 응답과 스트레스 무응답은 미관측으로 기록했다. 동기화 실패를 샘플 없음으로 처리하지 않았다. 별도 시험에서 수동 측정과 설정 조회 응답을 구분했고 진단 경로에서 새로운 측정 명령과 설정 쓰기가 없음을 확인했다.
- 새해 자정과 시계 역행, 재시작과 세션 변경, 30일 제한, 용량 순환, 기록 대기열 초과, 폴더 접근 실패, 공유 중 회전, 범위 밖 파일 차단, 삭제, 테스트 식별자·수치·오류 문자열 제외를 확인했다.
- 합성 화면은 build/shadcn-previews/diagnostics-enabled.png, diagnostics-timeline.png, diagnostics-confirm.png에 있다. 테스트 근거는 build/diagnostic-focus.log, diagnostic-seoul.log, diagnostic-full.log, date-control.log, diagnostic-analysis.log, diagnostic-ios-final.log, diagnostic-android-final.log에 있다. 모두 커밋 대상에서 제외했다.

## 실제 환경에서 아직 확인하지 않은 항목

실제 2주 착용 중 공백, 링 펌웨어의 내부 정기 측정 실행 여부, 장치 연결, 실기기 운영체제의 파일 보호 및 받는 앱의 첨부 처리, 메일 송신, Release 빌드와 배포는 검증하지 않았다. 사용자가 켜기 전의 기록과 앱이 관찰하지 못한 구간은 소급 복원할 수 없다. 향후 실물 로그 분석은 날짜별로 송수신과 저장 단계가 확인되는 범위에 한정한다.
