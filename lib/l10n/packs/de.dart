const deMessages = r'''
목표 편집|Ziele bearbeiten
일일 활동 목표|Tägliche Aktivitätsziele
저장|Speichern
정수를 입력해 주세요 ({min}~{max}).|Gib eine ganze Zahl von {min} bis {max} ein.
{min}~{max} km를 소수 둘째 자리까지 입력해 주세요.|Gib {min} bis {max} km mit höchstens zwei Nachkommastellen ein.
목표를 저장하지 못했어요.|Deine Ziele konnten nicht gespeichert werden.
측정 데이터|Aufgezeichnete Messwerte
다음 {slot}에는 이전과 비슷한 조건에서 재보세요.|Miss das nächste Mal ({slot}) unter ähnlichen Bedingungen.
다음 {slot} 측정에 당시 하던 일을 같이 기록해 보세요.|Notiere bei der nächsten Messung ({slot}), was du gerade machst.
3일 연속 {slot} 산소포화도가 이전보다 높았어요.|Deine Sauerstoffsättigung lag zur gleichen Tageszeit ({slot}) an drei Tagen in Folge höher.
3일 연속 {slot} 산소포화도가 이전보다 낮았어요.|Deine Sauerstoffsättigung lag zur gleichen Tageszeit ({slot}) an drei Tagen in Folge niedriger.
최근 3일 평균 {value} · 차이 {diff} · {n}회|3-Tage-Mittel: {value} · Unterschied: {diff} · {n} Messungen
수면 인사이트|Dein Schlaf
활동 인사이트|Deine Aktivität
{h}시간 {m}분|{h} Std. {m} Min.
{n}걸음|{n} Schritte
이전 기록보다 {value} 적었어요.|Das sind {value} weniger als bei deinen früheren Aufzeichnungen.
이전 기록보다 {value} 많았어요.|Das sind {value} mehr als bei deinen früheren Aufzeichnungen.
비교할 야간 수면 기록이 없어요.|Es fehlen vergleichbare Aufzeichnungen aus früheren Nächten.
비교할 하루 걸음 기록이 없어요.|Es fehlen vergleichbare tägliche Schrittzahlen.
이 날짜에 기록된 {value}|An diesem Tag aufgezeichnet: {value}
비교에 사용할 앞선 기록이 더 필요해요.|Für den Vergleich sind mehr frühere Aufzeichnungen nötig.
최근 14일 중 비교 가능 {n}일 · 최소 5일 필요|Vergleichbare Tage in den letzten 14 Tagen: {n} · Mindestens 5 nötig
선택 기록 {value} · 이전 {n}일 중앙값 {baseline}|Ausgewählter Wert: {value} · Median der früheren Tage ({n}): {baseline}
다음 취침 계획을 잡을 때 평소 수면 시간과 다음 기상 시각을 함께 참고해 보세요.|Richte deine nächste Schlafenszeit danach aus, wie lange du gewöhnlich schläfst und wann du aufstehen möchtest.
잠든 시각과 일어난 시각을 함께 보면 어느 쪽이 달라졌는지 확인할 수 있어요.|Vergleiche Einschlaf- und Aufwachzeit, um zu sehen, welche sich verändert hat.
비슷한 일정의 하루를 골라 날짜별 걸음수를 비교해 보세요.|Vergleiche deine Schrittzahl mit der eines Tages, an dem du einen ähnlichen Ablauf hattest.
언어|Sprache
시스템 설정 따르기|Sprache des Geräts
휴대폰의 앱 언어 또는 시스템 언어를 사용합니다.|Verwendet die für diese App oder dein Gerät eingestellte Sprache.
언어 설정을 저장하지 못했습니다.|Die Spracheinstellung konnte nicht gespeichert werden.
가톨릭|Glaube
헬스케어|Gesundheit
설정|Einstellungen
시스템 설정|Systemeinstellungen
개인정보 처리방침|Datenschutzerklärung
서비스 이용약관|Nutzungsbedingungen
문의하기|Kontakt
앱 정보|Über die App
버그 신고|Problem melden
건강 모니터링 설정|Gesundheitsüberwachung
배터리·충전 알림|Akku- und Ladehinweise
Apple 건강|Apple Health
펌웨어 업데이트|Firmware-Update
측정 범위|Gemessener Bereich
일별 측정 범위|Tägliche Messbereiche
주별 측정 범위|Wöchentliche Messbereiche
이전 측정|Vorherige Messung
다음 측정|Nächste Messung
기록된 밤 평균|Durchschnitt pro aufgezeichneter Nacht
이전 수면 구간|Vorheriger Schlafabschnitt
다음 수면 구간|Nächster Schlafabschnitt
{time}에 일어났어요|Du bist um {time} aufgewacht.
MAC 주소|MAC-Adresse
수면 단계|Schlafphasen
최근 측정|Letzte Messung
심박 인사이트|Deine Herzfrequenz
혈중산소 인사이트|Deine Sauerstoffsättigung
점|Punkte
%p|Prozentpunkte
링 추정 점수|Vom Ring geschätzter Wert
링 추정 스트레스 점수|Vom Ring geschätzter Stresswert
{slot} 평균이 내 이전 기록보다 {diff} 높았어요.|Dein Durchschnitt in diesem Zeitfenster ({slot}) lag um {diff} über deinem bisherigen Vergleichswert.
{slot} 평균이 내 이전 기록보다 {diff} 낮았어요.|Dein Durchschnitt in diesem Zeitfenster ({slot}) lag um {diff} unter deinem bisherigen Vergleichswert.
선택일 평균 {value} · 측정 {n}회|Ausgewählter Tag: Mittelwert {value} · {n} Messungen
같은 시간대 {days}일의 중앙값 {value} · 측정 {n}회|Median der früheren Tagesmittel zur gleichen Zeit (Tage: {days}): {value} · {n} Messungen
기록한 {days}일 모두 {late} 평균이 더 높았어요.|Der Durchschnitt in diesem Zeitfenster ({late}) war an allen Vergleichstagen höher (Tage: {days}).
기록한 {days}일 모두 {late} 평균이 더 낮았어요.|Der Durchschnitt in diesem Zeitfenster ({late}) war an allen Vergleichstagen niedriger (Tage: {days}).
{days}일 중 {n}일, {late} 평균이 더 높았어요.|Der Durchschnitt in diesem Zeitfenster ({late}) war an {n} von {days} Vergleichstagen höher.
{days}일 중 {n}일, {late} 평균이 더 낮았어요.|Der Durchschnitt in diesem Zeitfenster ({late}) war an {n} von {days} Vergleichstagen niedriger.
날짜별 차이의 중앙값 {diff} · 측정 {n}회|Median der Unterschiede je Vergleichstag: {diff} · {n} Messungen
비교 기록 {dates}|Verglichene Messungen: {dates}
앱 자동 측정|Automatische Messungen der App
직접 측정|Manuelle Messungen
오전|vormittags
오후|nachmittags
측정 {n}회|Messungen: {n}
이 기간의 측정 {n}회로 계산했어요.|Berechnungsgrundlage: {n} Messungen in diesem Zeitraum.
처음 관측된 시각|Erster Messzeitpunkt
처음 관측된 기간|Erster Zeitraum mit Messungen
측정 요약|Messübersicht
건강 지표|Gesundheitswerte
일상 기록|Tagesübersicht
기기 관리|Geräteeinstellungen
앱 관리|App-Einstellungen
건강 요약|Gesundheitsübersicht
날짜 선택|Datum auswählen
이전 달|Vorheriger Monat
다음 달|Nächster Monat
닫기|Schließen
스마트링이 연결된 뒤 다시 새로고침해 주세요.|Verbinde deinen Ring und aktualisiere die Daten erneut.
다른 스마트링 작업이 끝난 뒤 다시 새로고침해 주세요.|Warte, bis der Ring den aktuellen Vorgang beendet hat, und aktualisiere dann erneut.
스마트링 기록을 가져오지 못했습니다.|Die gespeicherten Messwerte des Rings konnten nicht abgerufen werden.
차트|Diagramm
뒤로|Zurück
저장된 기록을 불러오지 못했어요.|Die gespeicherten Messwerte konnten nicht geladen werden.
기록된 현지 시각|Aufgezeichnete Ortszeit
이 날짜에 기록된 활동이 없어요.|Für dieses Datum ist keine Aktivität aufgezeichnet.
이 날짜의 시간대별 활동 기록이 없어요.|Für dieses Datum gibt es keine stündlichen Aktivitätsdaten.
불러오는 중|Wird geladen
새로고침|Aktualisieren
기도 기록을 저장하지 못했습니다.|Der Gebetseintrag konnte nicht gespeichert werden.
기록 시작|Aufzeichnung starten
기록 마치기|Aufzeichnung beenden
1단 추가|Ein Gesätz hinzufügen
스마트링 연결|Ring verbinden
스마트링|Smartring
연결하기|Verbinden
연결 끊기|Verbindung trennen
스마트링 연결을 끊었습니다.|Die Verbindung zum Ring wurde getrennt.
스마트링 검색 중|Ringe werden gesucht
스마트링 연결 중|Verbindung zum Ring wird aufgebaut
연결 준비 중|Verbindung wird vorbereitet
이전 연결 정리가 끝나면 자동으로 연결해요.|Die Verbindung wird automatisch hergestellt, sobald die vorherige getrennt ist.
이전 연결을 정리하지 못했어요. 잠시 후 다시 시도해 주세요.|Die vorherige Verbindung konnte nicht getrennt werden. Versuche es gleich noch einmal.
스마트링을 찾았어요|Ring gefunden
탐색을 마쳤어요|Suche abgeschlossen
주변 기기 탐색|Geräte in der Nähe
스마트링 검색 오류|Fehler bei der Ringsuche
스마트링 검색이 끝났는지 확인하지 못했어요. 다시 탐색해 주세요.|Das Ende der Suche konnte nicht bestätigt werden. Starte die Suche erneut.
주변 기기 UUID|UUID des Geräts in der Nähe
기기 ID|Geräte-ID
연결할 스마트링을 선택해 주세요|Wähle den Ring aus, den du verbinden möchtest.
탐색 중|Suche läuft
다시 탐색|Erneut suchen
주변 스마트링을 찾고 있어요|Wir suchen nach Ringen in deiner Nähe …
아직 발견된 스마트링이 없어요|Noch keinen Ring gefunden.
최근 연결한 기기|Zuletzt verbundene Geräte
최근 연결된 기기|Zuletzt verbundene Geräte
연결됨|Verbunden
연결된 스마트링|Verbundener Ring
연결된 스마트링 없음|Kein Ring verbunden
자동 재연결 대기|Wartet auf erneute Verbindung
(이름 없음)|(Unbenanntes Gerät)
유효한 기기 주소가 없습니다.|Dieses Gerät hat keine gültige Adresse.
스마트링과 연결하고 있어요|Dein Ring wird verbunden …
반지가 가까이 있는지 확인한 뒤\n잠시만 기다려 주세요|Lass den Ring in der Nähe und warte einen Moment.
연결이 끝나면 건강 데이터를\n바로 확인할 수 있어요|Sobald der Ring verbunden ist, kannst du deine Gesundheitsdaten ansehen.
로그아웃|Abmelden
알림 권한이 필요합니다. 설정에서 알림을 허용해 주세요.|Erlaube Mitteilungen in den Einstellungen deines Geräts.
블루투스를 켠 뒤 다시 검색해 주세요.|Schalte Bluetooth ein und suche erneut.
설정에서 이 앱의 블루투스 권한을 허용해 주세요.|Erlaube dieser App in den Einstellungen den Zugriff auf Bluetooth.
이 기기는 블루투스 스마트링 연결을 지원하지 않습니다.|Dieses Gerät kann nicht per Bluetooth mit einem Smartring verbunden werden.
블루투스가 준비되지 않았습니다. 다시 검색해 주세요.|Bluetooth ist noch nicht bereit. Suche erneut.
스마트링 검색을 시작하지 못했어요. 블루투스 상태를 확인해 주세요.|Die Suche konnte nicht gestartet werden. Prüfe Bluetooth und versuche es erneut.
설정에서 앱의 주변 기기 권한을 허용해 주세요.|Erlaube der App in den Einstellungen den Zugriff auf Geräte in der Nähe.
스마트링 검색을 위해 위치 권한을 허용해 주세요.|Erlaube den Standortzugriff, um nach Ringen zu suchen.
블루투스·근처 기기 권한을 허용한 뒤 다시 시도해 주세요.|Erlaube den Zugriff auf Bluetooth und Geräte in der Nähe. Versuche es dann erneut.
위치 서비스를 켜고 권한을 허용한 뒤 다시 시도해 주세요.|Schalte die Ortungsdienste ein und erlaube den Zugriff. Versuche es dann erneut.
블루투스 탐색을 시작하지 못했어요. 권한 설정을 확인해 주세요.|Die Gerätesuche konnte nicht gestartet werden. Prüfe die Bluetooth-Berechtigungen.
연결에 실패했습니다. 다시 시도해 주세요.|Die Verbindung konnte nicht hergestellt werden. Versuche es erneut.
연결에 실패했습니다. 다시 검색해 주세요.|Die Verbindung konnte nicht hergestellt werden. Suche erneut.
최신 데이터를 동기화하고 있습니다…|Neueste Daten werden synchronisiert …
기기가 연결되지 않았습니다.\n연결 후 현재 데이터로 갱신됩니다.|Kein Ring verbunden. Verbinde deinen Ring, um die neuesten Daten zu sehen.
심박수|Herzfrequenz
혈중 산소 포화도|Sauerstoffsättigung
혈중산소포화도|Sauerstoffsättigung
혈중산소|Sauerstoffsättigung
산소포화도|Sauerstoffsättigung
스트레스|Stress
수면|Schlaf
활동|Aktivität
걸음수|Schritte
걸음|Schritte
거리|Strecke
칼로리|Kalorien
배터리|Akku
충전 중|Akku wird geladen
배터리 조회 중…|Akkustand wird geprüft …
배터리 —|Akku —
데이터 없음|Keine Daten
측정 데이터 없음|Noch keine Messwerte
수면 데이터 없음|Keine Schlafdaten
지난 밤 수면 없음|Letzte Nacht wurde kein Schlaf aufgezeichnet.
불러오기 오류|Daten konnten nicht geladen werden
대기 중|Wartet …
방금 전|Gerade eben
오늘|Heute
평균|Durchschnitt
최소|Min.
최대|Max.
수면 점수|Schlafwert
점수|Punkte
얕은 수면|Leichtschlaf
렘 수면|REM-Schlaf
깊은 수면|Tiefschlaf
깸|Wach
깨어|Wach
깊은|Tief
얕은|Leicht
안정|Im üblichen Bereich
주의|Achtung
경고|Warnung
위험|Hohes Risiko
심각|Kritisch
80% 미만 주의|Unter 80 % · Achtung
80% 미만 · 주의|Unter 80 % · Achtung
90% 이상|Ab 90 %
1일|1 Tag
1주|1 Woche
1개월|1 Monat
3개월|3 Monate
측정하기|Messen
실시간 데이터|Live-Daten
측정이 끝날 때까지 손가락을 가만히 두세요.|Halte den Finger bis zum Ende der Messung ruhig.
측정 중 받은 값|Empfangener Wert
동기화 대기 중|Warten auf Synchronisierung
동기화가 끝나면 자동으로 측정해요.|Die Messung startet automatisch, sobald die Synchronisierung abgeschlossen ist.
동기화가 아직 진행 중이에요. 완료 후 다시 측정해 주세요.|Die Synchronisierung läuft noch. Versuche es danach erneut.
측정 준비 중|Messung wird vorbereitet
블루투스 연결됨 · 측정 준비 중|Bluetooth verbunden · Messung wird vorbereitet
링이 준비되면 측정을 시작해요.|Die Messung beginnt, sobald der Ring bereit ist.
측정 중…|Messung läuft …
측정 완료|Messung abgeschlossen
스마트링이 연결되어 있지 않아요.\n설정에서 반지 연결을 확인해 주세요.|Dein Ring ist nicht verbunden. Prüfe die Verbindung in den Einstellungen.
반지 연결·준비가 완료된 후 측정해 주세요.\n잠시 후 다시 시도해 주세요.|Warte, bis dein Ring verbunden und bereit ist. Versuche es dann erneut.
산소포화도 측정 중…\n약 20~40초 걸려요.\n손가락을 움직이지 마세요.|Sauerstoffsättigung wird gemessen … Halte deinen Finger etwa 20–40 Sekunden lang still.
심박수 측정 중…\n약 10~30초 걸려요.\n손가락을 움직이지 마세요.|Herzfrequenz wird gemessen … Halte deinen Finger etwa 10–30 Sekunden lang still.
스트레스 측정 중…\n약 20~40초 걸려요.\n손가락을 움직이지 마세요.|Stress wird gemessen … Halte deinen Finger etwa 20–40 Sekunden lang still.
스트레스 측정 중…\n약 20~60초 걸릴 수 있어요.\n반지를 꽉 끼우고 손가락을 움직이지 마세요.|Stress wird gemessen … Der Ring sollte gut sitzen. Halte deinen Finger etwa 20–60 Sekunden lang still.
측정 중 문제가 발생했어요.\n잠시 후 다시 시도해 주세요.|Die Messung konnte nicht abgeschlossen werden. Versuche es gleich noch einmal.
심박수 자동 측정 간격|Intervall für automatische Herzfrequenzmessung
기본값 60분|Standard: 60 Min.
기본 60분 (장치 확인 전)|Standard: 60 Min. (noch nicht bestätigt)
60분 고정 (장치 확인 전)|Fest eingestellt: 60 Min. (noch nicht bestätigt)
걸음수 · 수면 · 활동|Schritte, Schlaf und Aktivität
제공 SDK의 해당 항목 켜기/끄기 설정 명세가 없어 변경하지 않습니다.|Diese Funktionen lassen sich am Ring nicht ein- oder ausschalten.
장치 설정 다시 읽기|Ringeinstellungen erneut laden
스마트링 연결을 확인하거나 다른 작업이 끝난 뒤 다시 시도해 주세요.|Prüfe, ob dein Ring verbunden ist, oder warte, bis der laufende Vorgang abgeschlossen ist.
스마트링 연결이 바뀌었습니다. 다시 시도해 주세요.|Die Ringverbindung hat sich geändert. Versuche es erneut.
스마트링이 요청한 설정을 적용하지 않았습니다. 장치 설정을 다시 읽어 주세요.|Der Ring hat die Änderung nicht übernommen. Lade seine Einstellungen erneut.
묵주기도|Rosenkranz
반지로 기도 단수를 기록하세요.|Zähle die Gesätze des Rosenkranzes mit deinem Ring.
묵주기도 단수기도|Bete den Rosenkranz und zähle die Gesätze.
가톨릭정보|Katholische Angebote
가톨릭 정보|Katholische Angebote
매일미사·성경·성가 등 모아보기|Tägliche Messe, Bibel und Kirchenlieder
오늘의 신비|Die heutigen Rosenkranzgeheimnisse
오늘의 묵상과 성경 구절|Meditationen und Schriftlesungen für heute
오늘의 묵상|Heutige Meditation
기도 기록|Gebetsverlauf
묵주기도 통계와 기록|Rosenkranzverlauf und Statistik
묵주기도 통계|Rosenkranzstatistik
단|Gesätze
봉헌하기|Gebete darbringen
WYD 봉헌하기|Gebete für den Weltjugendtag darbringen
취소|Abbrechen
기도 기록을 먼저 마쳐 주세요.|Beende zuerst deine Gebetsaufzeichnung.
봉헌할 기도 기록이 없습니다.\n기도를 기록한 뒤 다시 시도해 주세요.|Es sind noch keine Gebete zum Darbringen vorhanden. Erfasse zuerst ein Gebet.
봉헌 처리에 실패했습니다. 다시 시도해 주세요.|Dein Gebet konnte nicht übermittelt werden. Versuche es erneut.
봉헌 처리 중 오류가 발생했습니다.|Dein Gebet konnte nicht übermittelt werden.
스마트링 연결 후 기록을 시작해 주세요.|Verbinde deinen Ring, bevor du aufzeichnest.
기록을 중단하시려면 클릭하세요.|Tippe, um die Aufzeichnung zu beenden.
기록을 시작하시려면 클릭하세요.|Tippe, um die Aufzeichnung zu starten.
매일미사|Tägliche Messe
오늘의 전례와 복음|Liturgie und Evangelium des Tages
가톨릭 성경|Katholische Bibel
한국천주교회 공식 성경|Offizielle Bibelausgabe der katholischen Kirche in Korea (Koreanisch)
가톨릭 성가|Katholische Kirchenlieder
전례 성가 모음|Sammlung liturgischer Gesänge
기도 · 묵상|Gebet und Meditation
기도문|Gebete
교회 기도문 모음|Sammlung katholischer Gebete
거룩한 독서|Geistliche Lesung
영성 독서 플레이리스트|Wiedergabeliste: geistliche Lesungen
미디어 · 커뮤니티|Medien und Gemeinschaft
평화방송(PBC)|Peace Broadcasting (PBC)
가톨릭 공영방송|Katholischer Rundfunksender
세계 청년의 날 커뮤니티|Weltjugendtags-Community
매일미사·성경·성가·기도문을 한곳에서|Tägliche Messe, Bibel, Kirchenlieder und Gebete an einem Ort
WYD 커뮤니티|Weltjugendtags-Community
WYD 커뮤니티 기능은 준비 중입니다.|Die Weltjugendtags-Community ist bald verfügbar.
연결된 반지의 버전을 확인하는 중입니다.|Die Firmware deines Rings wird geprüft …
반지 버전 확인 중|Ring-Firmware wird geprüft
반지 업데이트|Ring-Update
공식 업데이트 확인|Nach offiziellem Update suchen
공식 펌웨어를 확인하고 있어요.|Offizielle Firmware wird geprüft…
설치할 새 버전이 있어요.|Eine neue Version steht zur Installation bereit.
이 반지는 최신 버전이에요.|Die Firmware deines Rings ist aktuell.
공식 펌웨어를 내려받고 확인하고 있어요.|Offizielle Firmware wird heruntergeladen und geprüft…
반지에 펌웨어를 전송하고 있어요.|Firmware wird auf deinen Ring übertragen…
반지가 다시 연결되면 설치된 버전을 확인해요.|Sobald dein Ring wieder verbunden ist, prüfen wir die installierte Version.
새 펌웨어 버전을 확인했어요.|Die neue Firmware-Version ist auf deinem Ring bestätigt.
업데이트를 확인하지 못했어요. 연결과 공식 펌웨어 정보를 확인해 주세요.|Es ließ sich nicht prüfen, ob ein Update verfügbar ist. Prüfe die Verbindung und die Firmware-Angaben des Herstellers.
설치 결과를 확인하지 못했어요. 반지를 다시 연결한 후 버전을 확인해 주세요. 다시 설치하지 마세요.|Die Installation ließ sich nicht bestätigen. Verbinde deinen Ring erneut und prüfe die installierte Version. Installiere das Update nicht noch einmal.
다른 반지 작업이 끝나면 다시 시도해 주세요.|Versuche es erneut, sobald der Ring den aktuellen Vorgang abgeschlossen hat.
이 앱에는 이 기기에 필요한 업데이트 모듈이 없어요.|Dieser App fehlt das für dein Gerät benötigte Update-Modul.
업데이트하려면 반지 배터리가 50% 이상이어야 해요.|Lade deinen Ring vor dem Update auf mindestens 50 % auf.
설치를 시작한 후에는 취소할 수 없어요. 앱을 열어 두고 반지를 휴대폰 가까이에 두세요.|Nach dem Start lässt sich die Installation nicht abbrechen. Lass die App geöffnet und den Ring in der Nähe deines Handys.
설치할 버전|Zu installierende Version
설치된 버전 확인|Installierte Version prüfen
설치 전 확인|Vor der Installation
설치가 거부되었어요. 반지 상태와 업데이트 모듈을 확인해 주세요.|Die Installation wurde abgelehnt. Prüfe den Status des Rings und das Update-Modul.
반지 소프트웨어|Ringsoftware
이 반지에 설치할 더 최신의 공식 업데이트가 없어요.|Für diesen Ring ist kein neueres offizielles Update verfügbar.
설치 결과가 확인되기 전에는 반지의 다른 기능을 사용할 수 없어요. 버전 확인이 계속 실패하면 고객지원에 문의해 주세요.|Die anderen Ringfunktionen stehen erst wieder zur Verfügung, wenn das Ergebnis der Installation bestätigt wurde. Wenn du die Version weiterhin nicht prüfen kannst, wende dich an den Kundendienst.
제조사 서버에는 반지 모델명만 보내요. 건강 기록은 보내지 않아요.|Wir senden nur den Modellnamen des Rings an den Server des Herstellers, keine Gesundheitsdaten.
현재 펌웨어|Aktuelle Firmware
하드웨어 리비전|Hardware-Revision
업데이트 가능 여부 확인|Nach Updates suchen
업데이트 설치|Update installieren
반지 연결 설정|Verbindungseinstellungen des Rings
이 환경에서는 펌웨어 업데이트를 지원하지 않습니다.|In dieser Umgebung sind keine Firmware-Updates möglich.
반지를 연결한 뒤 다시 확인해 주세요.|Verbinde deinen Ring und prüfe es erneut.
이전 버전 확인을 마칠 때까지 기다려 주세요.|Warte, bis die laufende Prüfung abgeschlossen ist.
반지 연결이 변경되었습니다. 다시 확인해 주세요.|Die Ringverbindung hat sich geändert. Prüfe es erneut.
반지 버전을 읽지 못했습니다. 연결을 확인한 뒤 다시 시도해 주세요.|Die Firmware-Version konnte nicht gelesen werden. Prüfe die Verbindung und versuche es erneut.
반지가 필요한 버전 정보를 제공하지 않아 설치할 수 없습니다.|Der Ring hat die für die Installation nötigen Versionsdaten nicht übermittelt.
이 반지에 맞는 제조사 공식 업데이트를 확인하지 못해 설치할 수 없습니다.|Für diesen Ring konnte kein offizielles Update des Herstellers bestätigt werden.
반지를 연결한 뒤 버전을 확인할 수 있습니다.|Verbinde deinen Ring, um seine Firmware-Version zu prüfen.
연결된 반지의 버전과 업데이트 가능 여부를 확인해 주세요.|Hier findest du die Firmware-Version deines Rings und verfügbare Updates.
문서를 불러오지 못했습니다.|Das Dokument konnte nicht geöffnet werden.
공식 문서는 한국어로 제공됩니다.|Das offizielle Dokument ist auf Koreanisch verfügbar.
문의 이메일|E-Mail für den Support
이메일 보내기|E-Mail senden
서비스 이용·기기 연결·개인정보 등 문의 사항이 있으시면 아래 이메일로 연락해 주세요.|Schreib uns bei Fragen zur App, zur Ringverbindung oder zum Datenschutz.
앱에 대한 상세 정보는 준비 중입니다.|Weitere Informationen zur App folgen.
버그 신고 양식은 준비 중입니다.|Das Formular für Problemmeldungen ist bald verfügbar.
제목|Betreff
상세 내용|Beschreibung
추후 입력 가능|Noch nicht verfügbar
제출 (준비 중)|Senden (bald verfügbar)
내용을 준비 중입니다.\n추후 업데이트될 예정이에요.|Dieser Inhalt folgt in Kürze.
수면 데이터를 불러오지 못했습니다. 다시 시도해 주세요.|Die Schlafdaten konnten nicht geladen werden. Versuche es erneut.
(충분한 데이터가 모이지 않았습니다.)|(Noch nicht genug Daten.)
시작하기|Loslegen
스마트링을 연결하고\n묵주기도와 건강 관리를 시작하세요|Verbinde deinen Ring, um deine Gesundheit im Blick zu behalten und den Rosenkranz zu beten.
설정 탭에서 기기를 연결할 수 있습니다.|Deinen Ring kannst du in den Einstellungen verbinden.
앱으로 이동|App öffnen
묵주와 건강을 함께하는 스마트링|Ein Smartring für deinen Rosenkranz und deine Gesundheit
월요일|Montag
화요일|Dienstag
수요일|Mittwoch
목요일|Donnerstag
금요일|Freitag
토요일|Samstag
일요일|Sonntag
월|Mo.
화|Di.
수|Mi.
목|Do.
금|Fr.
토|Sa.
일|So.
환희의 신비|Freudenreiche Geheimnisse
고통의 신비|Schmerzhafte Geheimnisse
영광의 신비|Glorreiche Geheimnisse
빛의 신비|Lichtreiche Geheimnisse
기쁨과 감사의 묵상|Meditation über Freude und Dankbarkeit
사랑과 헌신의 묵상|Meditation über Liebe und Hingabe
부활과 희망의 묵상|Meditation über Auferstehung und Hoffnung
공개와 소명의 묵상|Meditation über Jesu Wirken und unsere Berufung
천사의 전언|Verkündigung an Maria
엘리사벳 방문|Maria besucht Elisabet
예수님의 탄생|Geburt Jesu
성전 봉헌|Darstellung des Herrn im Tempel
성전에서 찾으신 예수님|Wiederfinden Jesu im Tempel
겟세마니의 기도|Jesu Gebet am Ölberg
채찍에 맞으심|Geißelung Jesu
가시관 쓰심|Dornenkrönung Jesu
십자가를 지심|Jesus trägt das Kreuz
십자가상에서 돌아가심|Kreuzigung und Tod Jesu
부활|Auferstehung Jesu
승천|Christi Himmelfahrt
성령 강림|Herabkunft des Heiligen Geistes
성모 승천|Marias Aufnahme in den Himmel
성모 대관|Krönung Mariens
세례|Taufe Jesu
가나 혼잔|Hochzeit zu Kana
가나 혼인 잔치|Hochzeit zu Kana
하느님 나라 선포|Verkündigung des Reiches Gottes
거룩한 변모|Verklärung Jesu
마지막 만찬|Das letzte Abendmahl
성모 마리아께서 하느님의 뜻을 겸손히 받아들이신 순간을 묵상합니다. 오늘도 주님의 초대에 “fiat(그렇게 하시옵소서)”로 응해 봅시다.|Maria begegnet Gottes Ruf mit Vertrauen. Lass uns heute überlegen, wo auch wir mit einem offenen Ja antworten können.
“내 영혼이 주님을 찬송하며, 내 마음이 내 구주 안에서 기뻐 떨치네.” 이웃을 찾아가는 사랑과 기쁨을 나누는 마음을 기릅니다.|Maria freut sich über Gottes Nähe und besucht Elisabet. Auch wir können heute jemandem zeigen, dass wir an ihn denken.
겸손한 구유에서 태어나신 주님. 고요한 밤, 목자들에게 전해진 기쁜 소식처럼 오늘 하루에도 평화를 전하는 사람이 되어 봅시다.|Jesus kommt in einer einfachen Krippe zur Welt. Die Freude der Hirten lädt uns ein, heute jemandem Frieden und Zuversicht zu schenken.
시므온과 안나의 눈으로 주님을 바라보듯, 일상 속 작은 순간에서도 하느님의 임재를 발견해 봅시다.|Simeon und Hanna erkennen den Herrn. Bitten wir um einen wachen Blick für Gottes Gegenwart in den kleinen Dingen des Alltags.
“왜 저를 찾으셨나요?” — 아버지 일을 하는 예수님. 우리도 오늘 하루를 하느님 뜻 안에서 살아가기를 구합니다.|Im Tempel wird sichtbar, wie sehr Jesus auf seinen Vater ausgerichtet ist. Fragen wir uns, wo Gottes Wille heute in unserem Alltag Platz finden kann.
“내 마음은 슬픔에 죽게 되었으니, 깨어 있어 함께 기도합시다.” 고통 앞에서도 하느님과 동행하는 기도의 힘을 묵상합니다.|In Getsemani sucht Jesus im Gebet die Nähe des Vaters und wünscht sich die Nähe seiner Freunde. Auch wir dürfen unsere Not vor Gott bringen.
고통을 받으시며도 사랑을 포기하지 않으신 주님. 오늘 겪는 작은 고난도 사랑 안에 봉헌해 봅시다.|Trotz seines Leidens hört Jesus nicht auf zu lieben. Vertrauen wir ihm auch die kleinen Mühen dieses Tages an.
조롱과 고통 속에서도 참으신 주님. 우리도 받은 상처를 치유하며, 타인을 판단하지 않는 마음을 구합니다.|Jesus erträgt Spott und Schmerz. Bitten wir um Heilung für unsere Wunden und um einen Blick auf andere, der nicht vorschnell urteilt.
우리 죄를 대신 짊어지신 사랑. 오늘의 짐을 주님께 맡기고, 이웃의 짐을 함께 나누어 봅시다.|Jesus trägt aus Liebe die Last unserer Sünde. Geben wir ihm heute ab, was uns belastet, und helfen wir anderen, ihre Last zu tragen.
“다 이루어졌다.” — 완성된 사랑. 하루의 끝, 모든 것을 하느님께 맡기는 신뢰를 기릅니다.|Am Kreuz zeigt sich, wie weit Jesu Liebe reicht. Vertrauen wir Gott am Abend auch das an, was für uns heute unvollendet geblieben ist.
무덤이 비어 있음 — 죽음을 이기신 주님. 오늘도 절망 너머의 희망을 품고 살아갑니다.|Das leere Grab erinnert uns daran, dass der Tod nicht das letzte Wort hat. Welche Hoffnung können wir heute mitnehmen?
“내가 세상 끝날까지 너희와 함께 있겠다.” 혼자가 아님을 기억하며 하루를 시작합니다.|Die Himmelfahrt bedeutet nicht, dass Jesus uns allein lässt. Beginnen wir den Tag im Vertrauen auf seine Nähe.
불과 같은 성령, 담대한 증거. 오늘 필요한 용기와 지혜를 성령께 구합니다.|Der Heilige Geist gibt den Jüngern den Mut, Zeugnis abzulegen. Bitten wir um seine Weisheit und um den Mut, den wir heute brauchen.
찬미와 감사로 하느님을 높이신 성모님. 작은 일상 속에서도 감사의 기도를 이어갑니다.|Maria lobt Gott und bleibt dankbar. Suchen wir heute auch in kleinen Momenten einen Anlass zum Dankgebet.
모든 성도의 어머니 되신 성모님. 오늘 하루, 성모님의 중보 아래 우리 가족과 이웃을 봉헌합니다.|Maria ist den Glaubenden eine Mutter. Vertrauen wir ihr heute unsere Familien und die Menschen in unserer Umgebung an.
“이는 내 사랑하는 아들.” — 하느님의 사랑 안에서 우리 정체성을 묵상합니다.|Bei Jesu Taufe wird seine besondere Nähe zum Vater sichtbar. Denken wir darüber nach, was Gottes Liebe für unser eigenes Leben bedeutet.
필요한 이들의 간구에 응하신 주님. 오늘도 이웃의 필요에 관심을 기울여 봅시다.|In Kana nimmt Jesus die Not der Menschen wahr. Achten wir heute auf jemanden, der unsere Hilfe brauchen könnte.
“회개하고 복음을 믿으라.” 하루를 새로 시작하는 회개와 소망을 품습니다.|Jesu Botschaft öffnet einen Weg zur Umkehr und schenkt neue Hoffnung. Fragen wir uns, wo heute ein neuer Anfang möglich ist.
빛 가운데 드러나신 주님의 영광. 어두운 순간에도 빛을 잃지 않도록 믿음을 구합니다.|In der Verklärung leuchtet Jesu Herrlichkeit auf. Bitten wir um Glauben, damit wir dieses Licht auch in dunklen Zeiten nicht aus dem Blick verlieren.
사랑의 성찬, 우리와 함께 하시는 주님. 나눔과 섬김으로 그 사랑을 이어갑니다.|In der Eucharistie bleibt der Herr uns in Liebe nahe. Tragen wir diese Liebe weiter, indem wir teilen und einander dienen.
평균 심박수|Durchschnittliche Herzfrequenz
수면 중 심박수|Herzfrequenz im Schlaf
안정 시 심박수|Ruhepuls
평균 걸음수|Durchschnittliche Schrittzahl
목표 대비|Fortschritt zum Ziel
하루 간|Tagesdurchschnitt
변동폭|Schwankungsbreite
총 수면 시간|Gesamtschlafzeit
깸 횟수|Aufwachphasen
취침 규칙성|Regelmäßigkeit der Schlafenszeit
아직 데이터가 조금 더 모여야\n심박 메시지를 드릴 수 있어요.|Für einen Trend zur Herzfrequenz sind noch mehr Messungen nötig.
산소포화도가 미세하게 떨어진 상태예요.|Deine Sauerstoffsättigung lag etwas unter deinen üblichen Werten.
수면 중 상태를 한 번 점검해보는 게 좋겠어요.|Du kannst zum Vergleich auch deine Werte im Schlaf ansehen.
호흡과 산소 공급이 건강한 범위예요.|Deine Sauerstoffsättigung lag in deinem üblichen Bereich.
지금의 생활 패턴을 잘 유지해보세요.|Behalte deinen gewohnten Tagesrhythmus bei.
산소포화도 변동폭이 큰 편입니다.|Deine Sauerstoffsättigung schwankte stärker als sonst.
안정이 필요할 수 있어요.|Eine kurze Pause könnte dir guttun.
호흡 리듬이 안정적으로 유지되고 있습니다.|Deine Messwerte blieben gleichmäßig.
호흡 리듬이 대체로 안정적입니다.|Deine Messwerte waren überwiegend gleichmäßig.
요즘 심박수가 평소보다 살짝 높게 나왔어요.|Deine Herzfrequenz lag zuletzt etwas über deinen üblichen Werten.
몸이 조금 피곤한 건 아닌지, 오늘은 천천히 쉬어볼까요?|Wenn du dich müde fühlst, lass es heute etwas ruhiger angehen.
평균 심박수가 무난하게 유지되고 있어요.|Deine durchschnittliche Herzfrequenz blieb gleichmäßig.
지금 페이스 그대로 가도 좋아요.|Behalte dein gewohntes Tempo bei.
쉬고 있을 때 심박수가 평소보다 조금 높아요.|Dein Ruhepuls lag etwas über deinen üblichen Werten.
잠깐 숨 고르고 쉬는 시간을 가져보면 좋겠어요.|Nimm dir einen Moment, um durchzuatmen und dich auszuruhen.
안정 시 심박수가 평소처럼 잘 유지되고 있어요.|Dein Ruhepuls lag nahe an deinem üblichen Wert.
몸이 차분한 상태예요.|Deine Messwerte blieben gleichmäßig.
어젯밤 수면 중 심박 패턴이 평소랑 조금 달랐어요.|Deine Herzfrequenz beim Schlafen verlief letzte Nacht etwas anders als gewöhnlich.
오늘은 무리하지 말고, 몸 신호를 잘 들어봐 주세요.|Lass es heute ruhig angehen und achte darauf, wie du dich fühlst.
자는 동안 심박수가 잘 내려갔어요.|Deine Herzfrequenz ging im Schlaf zurück.
몸이 충분히 쉬었다는 신호예요.|Das kann auf eine Ruhephase hindeuten.
평소보다 활동량이 크게 적은 날이에요. (-30% 이하)|Du warst heute mindestens 30 % weniger aktiv als sonst.
오늘 활동량이 평소보다 줄었어요. (-10% ~ -30%)|Du warst heute 10–30 % weniger aktiv als sonst.
평소와 비슷한 활동량이에요. (±10% 이내)|Deine Aktivität lag nahe am üblichen Wert (bis zu 10 % Abweichung).
평소보다 많이 움직였어요!\n활동량이 증가했습니다. (+10% 이상)|Du warst heute mindestens 10 % aktiver als sonst.
달성률이 낮습니다.\n컨디션이 좋지 않았을 수 있어요. (60% 미만)|Du hast heute weniger als 60 % deines Aktivitätsziels erreicht.
오늘 활동 목표를 달성했어요! (100% 이상)\n수고 많았어요.|Du hast dein heutiges Aktivitätsziel erreicht. Gut gemacht!
평소보다 수면시간이 줄었어요.|Deine Schlafzeit war kürzer als sonst.
컨디션에 영향을 줄 수 있습니다.|Vielleicht merkst du den Unterschied heute.
총수면시간이 충분해요.|Du hast lange geschlafen.
오늘 컨디션이 좋을 가능성이 높아요.|Vielleicht fühlst du dich heute erholter.
총수면시간이 평소와 비슷해요.|Deine Schlafdauer war ähnlich wie sonst.
밤에 깨는 횟수가 늘었어요.|Du bist nachts öfter als gewöhnlich aufgewacht.
수면 안정성이 떨어진 신호입니다.|Dein Schlaf war möglicherweise stärker unterbrochen.
평소보다 뒤척임이 조금 많았어요.|Dein Schlaf war etwas unruhiger als sonst.
밤 동안 거의 깨지 않으셨어요.|Du bist in der Nacht nur selten aufgewacht.
깊고 안정적인 수면이었어요.|Dein Schlaf war tief und gleichmäßig.
취침 시간이 불규칙해지고 있어요.|Deine Schlafenszeit wird unregelmäßiger.
취침 패턴이 잘 유지되고 있어요.|Deine Schlafenszeit bleibt regelmäßig.
야간 HRV|Nächtliche Herzfrequenzvariabilität (HRV)
메시지를 불러오고 있어요...|Auswertung wird geladen …
메시지를 불러오지 못했어요.|Die Auswertung konnte nicht geladen werden.
잠시 후 다시 확인해 주세요.|Schau gleich noch einmal nach.
조금 더 모이면 알려드릴게요.|Sobald genug Daten vorliegen, zeigen wir dir mehr.
(알 수 없음)|(Unbekannt)
홈|Start
요약|Übersicht
건강 상태|Gesundheitszustand
상태|Status
알림|Hinweise
알림이 없습니다.|Keine Hinweise.
미확인 알림|Ungelesene Hinweise
건|Einträge
기관 연결|Betreuung
보호자/기관 연결|Betreuungspersonen und Dienste
담당 생활지원사와 보호자 연결 정보를 표시합니다.|Hier findest du die Kontaktdaten der Betreuungskraft und der betreuenden Person.
기기 상태|Gerätestatus
반지 상태|Ringstatus
배터리, 연결 상태, 펌웨어 버전을 표시합니다.|Prüfe Akkustand, Verbindungsstatus und Firmware-Version.
컨디션 점검|Wie fühlst du dich?
재연결 중|Verbindung wird erneut aufgebaut
연결 확인|Verbindung prüfen
트렌드|Trends
긴급 연락|Notfallkontakte
묵주기도 화면에서 손가락을 두드리며 기도하시면, 오늘의 묵상을 마음에 새기는 시간이 됩니다.|Tippe beim Rosenkranzgebet, um mitzuzählen, und nimm dir einen Moment für das heutige Geheimnis.
오늘의 심박 메시지|Deine Herzfrequenz heute
오늘의 건강 메세지|Deine Gesundheitswerte heute
평균 총 수면시간|Durchschnittliche Gesamtschlafzeit
평균 깸 시간|Durchschnittliche Wachzeit
평균 얕은수면시간|Durchschnittliche Leichtschlafdauer
평균 렘수면 시간|Durchschnittliche REM-Schlafdauer
평균 깊은수면시간|Durchschnittliche Tiefschlafdauer
유효한 측정값을 받지 못했습니다.|Es wurde kein gültiger Messwert empfangen.
지원하지 않는 측정입니다.|Diese Messung wird nicht unterstützt.
어젯밤 회복 데이터가 아직 없어요.\n수면 후 다시 확인보면 좋아요.|Für die letzte Nacht liegen noch keine Erholungsdaten vor. Schau nach dem nächsten Schlaf noch einmal nach.
지난 2주 평균과 비교할 HRV 데이터가 아직 없어요.|Für den Vergleich mit dem 14-Tage-Mittel sind noch nicht genug HRV-Daten vorhanden.
최근 2주 평균보다 회복 여력이 조금 떨어졌어요.|Dein Erholungswert lag etwas unter seinem 14-Tage-Mittel.
잠깐 쉬어가도 괜찮아요.|Gönn dir eine kurze Pause.
스트레스 반응이 무난하게 조절되고 있어요.|Deine Stresswerte blieben gleichmäßig.
지금 리듬 그대로 가도 좋아요.|Behalte deinen gewohnten Rhythmus bei.
휴식이 잘 받아들여지고 있어요.|Deine Ruhepausen scheinen dir gutzutun.
회복력이 올라가는 중이에요.|Dein Erholungswert steigt.
어젯밤 회복이 평소보다 낮았어요.|Dein Erholungswert lag letzte Nacht unter deinem üblichen Wert.
오늘은 가볍게 움직이는 게 좋아요.|Vielleicht tut dir heute sanfte Bewegung gut.
회복 지표가 며칠째 내려가고 있어요.|Dein Erholungswert ist seit einigen Tagen gesunken.
수면·휴식 패턴을 한번 점검해볼까요?|Schau dir an, wann und wie lange du schläfst und dich ausruhst.
어제보다 회복 지표가 조금 낮아졌어요.|Dein Erholungswert lag etwas unter dem von gestern.
오늘은 무리하지 않는 게 좋겠어요.|Lass es heute etwas ruhiger angehen.
회복 신호가 좋아 보여요.|Dein Erholungswert hat sich verbessert.
오늘 컨디션을 기대해도 괜찮아요.|Vielleicht fühlst du dich heute erholter.
어젯밤 회복이 평소랑 비슷해요.|Dein Erholungswert lag letzte Nacht nahe an deinem üblichen Wert.
지금 생활 패턴을 유지해보세요.|Behalte deinen gewohnten Tagesrhythmus bei.
이번 주|Diese Woche
이번 달|Dieser Monat
최근 3개월|Letzte drei Monate
평소보다 낮은 편이라 몸이 편안했을 수 있어요.|Der Wert war niedriger als sonst, möglicherweise in einer Ruhephase.
무난하게 유지되고 있어요.|Die Messwerte blieben gleichmäßig.
조금 활발한 편이에요. 충분히 쉬어주세요.|Der Wert lag etwas höher. Plane eine Pause ein.
평소보다 높은 편이라 오늘은 천천히 쉬어볼까요?|Der Wert lag höher als sonst. Lass es heute etwas ruhiger angehen.
휴식이 잘 된 순간이에요.|Das könnte eine Ruhephase gewesen sein.
몸이 차분해진 구간이 있었어요.|Es gab eine Phase mit niedrigeren Messwerten.
활동이나 긴장이 있었을 수 있어요.|Bewegung oder Anspannung könnten eine Rolle gespielt haben.
가벼운 운동이나 스트레스 때 흔히 나오는 수준이에요.|Solche Werte können bei leichter Bewegung oder Stress auftreten.
크게 벗어나지 않은 범위예요.|Der Messwert lag nahe an deinem üblichen Bereich.
조금만 더 움직여볼까요?|Mit etwas mehr Bewegung kommst du deinem Ziel näher.
아주 활발하게 움직인 하루였어요.|Du warst heute sehr aktiv.
미사 · 말씀|Messe und Heilige Schrift
확인|Bestätigen
동의|Ich stimme zu
수락|Annehmen
이전 날|Vorheriger Tag
다음 날|Nächster Tag
''';

const dePatterns = r'''
{1}: average {2} bpm|{1}: im Schnitt {2} bpm
{1}: lowest {2} bpm|{1}: Minimum {2} bpm
{1}: highest {2} bpm|{1}: Maximum {2} bpm
{1}: no heart rate data yet.|{1}: Noch keine Pulswerte.
You reached about {1}% of your goal today.|Du hast heute rund {1} % deines Ziels erreicht.
You reached about {1}% of your goal today!|Du hast heute rund {1} % deines Ziels erreicht!
Couldn’t open email. Write to {1} directly.|Die E-Mail-App konnte nicht geöffnet werden. Schreib direkt an {1}.
{1}:00|{1}:00
Goal: {1} steps|Ziel: {1} Schritte
Couldn’t disconnect the ring.|Der Ring konnte nicht getrennt werden.
Couldn’t load the data.|Die Daten konnten nicht geladen werden.
Automatic interval: {1} min|Automatische Messung alle {1} Min.
{1} min|{1} Min.
{1} min ago|Vor {1} Min.
{1} h ago|Vor {1} Std.
{1} h {2} min ago|Vor {1} Std. {2} Min.
Yesterday|Gestern
{1} days ago|Vor {1} Tagen
{1} h {2} min|{1} Std. {2} Min.
Average: {1} h {2} min|Durchschnitt: {1} Std. {2} Min.
Bedtime {1} · Wake-up {2}|Eingeschlafen {1} · Aufgewacht {2}
Charging · {1}|Lädt · {1}
Reconnecting to {1}…|Verbindung mit {1} wird wiederhergestellt…
Connected to {1}|Mit {1} verbunden
{1}\nPlease wait a moment.|{1}\nBitte warte einen Moment.
Heart rate: {1}|Puls: {1}
Blood oxygen: {1}|Sauerstoffsättigung: {1}
Ring-estimated stress score: {1} pts|Vom Ring geschätzter Stresswert: {1} Punkte
Version {1} ({2})|Version {1} ({2})
1 decade|1 Gesätz
{1} decades|{1} Gesätze
Offer your {1} for World Youth Day Seoul 2027?|Möchtest du {1} für den Weltjugendtag in Seoul 2027 aufopfern?
Your offering of {1} was sent. Thank you.|Deine Aufopferung von {1} wurde übermittelt. Danke.
Five reflections: {1}|Fünf Betrachtungen: {1}
Focus on reflection {1} today.|Vertiefe dich heute in die Betrachtung Nr. {1}.
''';
