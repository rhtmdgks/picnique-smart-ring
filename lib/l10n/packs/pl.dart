const plMessages = r'''
목표 편집|Edytuj cele
일일 활동 목표|Dzienne cele aktywności
저장|Zapisz
정수를 입력해 주세요 ({min}~{max}).|Wpisz liczbę całkowitą od {min} do {max}.
{min}~{max} km를 소수 둘째 자리까지 입력해 주세요.|Wpisz od {min} do {max} km, z maksymalnie dwiema cyframi po przecinku.
목표를 저장하지 못했어요.|Nie udało się zapisać celów.
측정 데이터|Zapisane pomiary
다음 {slot}에는 이전과 비슷한 조건에서 재보세요.|Przy następnym pomiarze ({slot}) postaraj się o podobne warunki.
다음 {slot} 측정에 당시 하던 일을 같이 기록해 보세요.|Przy następnym pomiarze ({slot}) zanotuj, co wtedy robisz.
3일 연속 {slot} 산소포화도가 이전보다 높았어요.|Saturacja była wyższa o tej samej porze ({slot}) przez trzy dni z rzędu.
3일 연속 {slot} 산소포화도가 이전보다 낮았어요.|Saturacja była niższa o tej samej porze ({slot}) przez trzy dni z rzędu.
최근 3일 평균 {value} · 차이 {diff} · {n}회|Średnia z 3 dni: {value} · różnica: {diff} · liczba pomiarów: {n}
수면 인사이트|Twój sen
활동 인사이트|Twoja aktywność
{h}시간 {m}분|{h} godz. {m} min
{n}걸음|Kroki: {n}
이전 기록보다 {value} 적었어요.|W porównaniu z wcześniejszymi zapisami: o {value} mniej.
이전 기록보다 {value} 많았어요.|W porównaniu z wcześniejszymi zapisami: o {value} więcej.
비교할 야간 수면 기록이 없어요.|Brakuje wcześniejszych zapisów nocnego snu do porównania.
비교할 하루 걸음 기록이 없어요.|Brakuje wcześniejszych dziennych zapisów liczby kroków do porównania.
이 날짜에 기록된 {value}|Zapis z tego dnia: {value}
비교에 사용할 앞선 기록이 더 필요해요.|Do porównania potrzeba więcej wcześniejszych zapisów.
최근 14일 중 비교 가능 {n}일 · 최소 5일 필요|Porównywalne dni w ostatnich 14 dniach: {n} · potrzeba co najmniej 5
선택 기록 {value} · 이전 {n}일 중앙값 {baseline}|Wybrany wynik: {value} · mediana z wcześniejszych dni ({n}): {baseline}
다음 취침 계획을 잡을 때 평소 수면 시간과 다음 기상 시각을 함께 참고해 보세요.|Planując porę snu, weź pod uwagę, ile zwykle śpisz i o której chcesz wstać.
잠든 시각과 일어난 시각을 함께 보면 어느 쪽이 달라졌는지 확인할 수 있어요.|Porównaj porę zaśnięcia i pobudki, by sprawdzić, która się zmieniła.
비슷한 일정의 하루를 골라 날짜별 걸음수를 비교해 보세요.|Porównaj liczbę kroków z wynikiem z dnia o podobnym planie.
언어|Język
시스템 설정 따르기|Zgodnie z ustawieniami urządzenia
휴대폰의 앱 언어 또는 시스템 언어를 사용합니다.|Aplikacja używa języka ustawionego dla niej lub dla całego urządzenia.
언어 설정을 저장하지 못했습니다.|Nie udało się zapisać ustawienia języka.
가톨릭|Wiara
헬스케어|Zdrowie
설정|Ustawienia
시스템 설정|Ustawienia systemowe
개인정보 처리방침|Polityka prywatności
서비스 이용약관|Regulamin
문의하기|Kontakt
앱 정보|Informacje o aplikacji
버그 신고|Zgłoś problem
건강 모니터링 설정|Monitorowanie zdrowia
배터리·충전 알림|Powiadomienia o baterii i ładowaniu
Apple 건강|Zdrowie Apple
펌웨어 업데이트|Aktualizacja oprogramowania pierścienia
측정 범위|Zakres pomiarów
일별 측정 범위|Dzienne zakresy pomiarów
주별 측정 범위|Tygodniowe zakresy pomiarów
이전 측정|Poprzedni pomiar
다음 측정|Następny pomiar
기록된 밤 평균|Średnia z nocy z zapisami
이전 수면 구간|Poprzedni odcinek snu
다음 수면 구간|Następny odcinek snu
{time}에 일어났어요|Pobudka była o {time}.
MAC 주소|Adres MAC
수면 단계|Fazy snu
최근 측정|Ostatni pomiar
심박 인사이트|Twoje tętno
혈중산소 인사이트|Twoja saturacja
점|pkt
%p|pkt proc.
링 추정 점수|Wynik szacowany przez pierścień
링 추정 스트레스 점수|Poziom stresu szacowany przez pierścień
{slot} 평균이 내 이전 기록보다 {diff} 높았어요.|Średnia o tej porze ({slot}) była o {diff} wyższa od dotychczasowej wartości odniesienia.
{slot} 평균이 내 이전 기록보다 {diff} 낮았어요.|Średnia o tej porze ({slot}) była o {diff} niższa od dotychczasowej wartości odniesienia.
선택일 평균 {value} · 측정 {n}회|Wybrany dzień: średnia {value} · liczba pomiarów: {n}
같은 시간대 {days}일의 중앙값 {value} · 측정 {n}회|Mediana wcześniejszych średnich o tej porze (liczba dni: {days}): {value} · liczba pomiarów: {n}
기록한 {days}일 모두 {late} 평균이 더 높았어요.|Średnia o tej porze ({late}) była wyższa we wszystkich dniach porównania (liczba dni: {days}).
기록한 {days}일 모두 {late} 평균이 더 낮았어요.|Średnia o tej porze ({late}) była niższa we wszystkich dniach porównania (liczba dni: {days}).
{days}일 중 {n}일, {late} 평균이 더 높았어요.|Średnia o tej porze ({late}) była wyższa w {n} z {days} porównywanych dni.
{days}일 중 {n}일, {late} 평균이 더 낮았어요.|Średnia o tej porze ({late}) była niższa w {n} z {days} porównywanych dni.
날짜별 차이의 중앙값 {diff} · 측정 {n}회|Mediana różnic w porównywanych dniach: {diff} · liczba pomiarów: {n}
비교 기록 {dates}|Porównane pomiary: {dates}
앱 자동 측정|Automatyczne pomiary aplikacji
직접 측정|Pomiary ręczne
오전|przed południem
오후|po południu
측정 {n}회|Liczba pomiarów: {n}
이 기간의 측정 {n}회로 계산했어요.|Do obliczeń użyto pomiarów z tego okresu. Ich liczba: {n}.
처음 관측된 시각|Pierwszy pomiar
처음 관측된 기간|Pierwszy okres z pomiarem
측정 요약|Podsumowanie pomiarów
건강 지표|Wskaźniki zdrowotne
일상 기록|Zapisy dzienne
기기 관리|Ustawienia urządzenia
앱 관리|Ustawienia aplikacji
건강 요약|Podsumowanie zdrowia
날짜 선택|Wybierz datę
이전 달|Poprzedni miesiąc
다음 달|Następny miesiąc
닫기|Zamknij
스마트링이 연결된 뒤 다시 새로고침해 주세요.|Połącz pierścień i odśwież dane ponownie.
다른 스마트링 작업이 끝난 뒤 다시 새로고침해 주세요.|Poczekaj na zakończenie bieżącej operacji pierścienia, a potem odśwież dane.
스마트링 기록을 가져오지 못했습니다.|Nie udało się odczytać historii pomiarów z pierścienia.
차트|Wykres
뒤로|Wróć
저장된 기록을 불러오지 못했어요.|Nie udało się wczytać zapisanych pomiarów.
기록된 현지 시각|Zapisana godzina lokalna
이 날짜에 기록된 활동이 없어요.|Dla tego dnia nie zapisano aktywności.
이 날짜의 시간대별 활동 기록이 없어요.|Dla tego dnia nie ma godzinowych danych aktywności.
불러오는 중|Wczytywanie
새로고침|Odśwież
기도 기록을 저장하지 못했습니다.|Nie udało się zapisać modlitwy.
기록 시작|Rozpocznij zapis
기록 마치기|Zakończ zapis
1단 추가|Dodaj dziesiątkę
스마트링 연결|Połącz pierścień
스마트링|Inteligentny pierścień
연결하기|Połącz
연결 끊기|Rozłącz
스마트링 연결을 끊었습니다.|Pierścień został rozłączony.
스마트링 검색 중|Wyszukiwanie pierścieni
스마트링 연결 중|Łączenie z pierścieniem
연결 준비 중|Przygotowywanie połączenia
이전 연결 정리가 끝나면 자동으로 연결해요.|Połączenie rozpocznie się automatycznie po zamknięciu poprzedniego.
이전 연결을 정리하지 못했어요. 잠시 후 다시 시도해 주세요.|Nie udało się zamknąć poprzedniego połączenia. Spróbuj ponownie za chwilę.
스마트링을 찾았어요|Znaleziono pierścień
탐색을 마쳤어요|Wyszukiwanie zakończone
주변 기기 탐색|Urządzenia w pobliżu
스마트링 검색 오류|Błąd wyszukiwania pierścienia
스마트링 검색이 끝났는지 확인하지 못했어요. 다시 탐색해 주세요.|Nie udało się potwierdzić zakończenia wyszukiwania. Wyszukaj ponownie.
주변 기기 UUID|UUID urządzenia w pobliżu
기기 ID|Identyfikator urządzenia
연결할 스마트링을 선택해 주세요|Wybierz pierścień, który chcesz połączyć.
탐색 중|Wyszukiwanie
다시 탐색|Wyszukaj ponownie
주변 스마트링을 찾고 있어요|Szukamy pierścieni w pobliżu…
아직 발견된 스마트링이 없어요|Nie znaleziono jeszcze pierścienia.
최근 연결한 기기|Ostatnio połączone urządzenia
최근 연결된 기기|Ostatnio połączone urządzenia
연결됨|Połączono
연결된 스마트링|Połączony pierścień
연결된 스마트링 없음|Brak połączonego pierścienia
자동 재연결 대기|Oczekiwanie na ponowne połączenie
(이름 없음)|(Urządzenie bez nazwy)
유효한 기기 주소가 없습니다.|To urządzenie nie ma prawidłowego adresu.
스마트링과 연결하고 있어요|Trwa łączenie z pierścieniem…
반지가 가까이 있는지 확인한 뒤\n잠시만 기다려 주세요|Trzymaj pierścień w pobliżu i chwilę poczekaj.
연결이 끝나면 건강 데이터를\n바로 확인할 수 있어요|Po połączeniu zobaczysz swoje dane zdrowotne.
로그아웃|Wyloguj się
알림 권한이 필요합니다. 설정에서 알림을 허용해 주세요.|Zezwól na powiadomienia w ustawieniach urządzenia.
블루투스를 켠 뒤 다시 검색해 주세요.|Włącz Bluetooth i wyszukaj ponownie.
설정에서 이 앱의 블루투스 권한을 허용해 주세요.|Zezwól tej aplikacji na dostęp do Bluetooth w ustawieniach.
이 기기는 블루투스 스마트링 연결을 지원하지 않습니다.|To urządzenie nie obsługuje połączeń z pierścieniem przez Bluetooth.
블루투스가 준비되지 않았습니다. 다시 검색해 주세요.|Bluetooth nie jest jeszcze gotowy. Wyszukaj ponownie.
스마트링 검색을 시작하지 못했어요. 블루투스 상태를 확인해 주세요.|Nie udało się rozpocząć wyszukiwania. Sprawdź Bluetooth i spróbuj ponownie.
설정에서 앱의 주변 기기 권한을 허용해 주세요.|W ustawieniach zezwól aplikacji na dostęp do urządzeń w pobliżu.
스마트링 검색을 위해 위치 권한을 허용해 주세요.|Zezwól na dostęp do lokalizacji, aby wyszukać pierścienie.
블루투스·근처 기기 권한을 허용한 뒤 다시 시도해 주세요.|Zezwól na dostęp do Bluetooth i urządzeń w pobliżu, a potem spróbuj ponownie.
위치 서비스를 켜고 권한을 허용한 뒤 다시 시도해 주세요.|Włącz usługi lokalizacji, zezwól na dostęp i spróbuj ponownie.
블루투스 탐색을 시작하지 못했어요. 권한 설정을 확인해 주세요.|Nie udało się wyszukać urządzeń. Sprawdź uprawnienia Bluetooth.
연결에 실패했습니다. 다시 시도해 주세요.|Nie udało się nawiązać połączenia. Spróbuj ponownie.
연결에 실패했습니다. 다시 검색해 주세요.|Nie udało się nawiązać połączenia. Wyszukaj ponownie.
최신 데이터를 동기화하고 있습니다…|Trwa synchronizowanie najnowszych danych…
기기가 연결되지 않았습니다.\n연결 후 현재 데이터로 갱신됩니다.|Brak połączenia. Połącz pierścień, aby zobaczyć najnowsze dane.
심박수|Tętno
혈중 산소 포화도|Saturacja krwi
혈중산소포화도|Saturacja krwi
혈중산소|Saturacja krwi
산소포화도|Saturacja
스트레스|Stres
수면|Sen
활동|Aktywność
걸음수|Kroki
걸음|kroków
거리|Dystans
칼로리|Kalorie
배터리|Bateria
충전 중|Ładowanie
배터리 조회 중…|Sprawdzanie poziomu baterii…
배터리 —|Bateria —
데이터 없음|Brak danych
측정 데이터 없음|Brak pomiarów
수면 데이터 없음|Brak danych o śnie
지난 밤 수면 없음|Brak zapisu snu z ostatniej nocy.
불러오기 오류|Nie udało się wczytać danych
대기 중|Oczekiwanie…
방금 전|Przed chwilą
오늘|Dzisiaj
평균|Średnia
최소|Min.
최대|Maks.
수면 점수|Ocena snu
점수|pkt
얕은 수면|Sen płytki
렘 수면|Sen REM
깊은 수면|Sen głęboki
깸|Czuwanie
깨어|Czuwanie
깊은|Głęboki
얕은|Płytki
안정|W typowym zakresie
주의|Uwaga
경고|Ostrzeżenie
위험|Wysokie ryzyko
심각|Krytyczny
80% 미만 주의|Poniżej 80% · uwaga
80% 미만 · 주의|Poniżej 80% · uwaga
90% 이상|Od 90%
1일|1 dzień
1주|1 tydzień
1개월|1 miesiąc
3개월|3 miesiące
측정하기|Zmierz
실시간 데이터|Dane na żywo
측정이 끝날 때까지 손가락을 가만히 두세요.|Trzymaj palec nieruchomo do końca pomiaru.
측정 중 받은 값|Odebrany wynik
동기화 대기 중|Oczekiwanie na synchronizację
동기화가 끝나면 자동으로 측정해요.|Pomiar rozpocznie się automatycznie po synchronizacji.
동기화가 아직 진행 중이에요. 완료 후 다시 측정해 주세요.|Synchronizacja nadal trwa. Spróbuj ponownie po jej zakończeniu.
측정 준비 중|Przygotowanie pomiaru
블루투스 연결됨 · 측정 준비 중|Bluetooth połączony · Przygotowanie pomiaru
링이 준비되면 측정을 시작해요.|Pomiar rozpocznie się, gdy pierścień będzie gotowy.
측정 중…|Trwa pomiar…
측정 완료|Pomiar zakończony
스마트링이 연결되어 있지 않아요.\n설정에서 반지 연결을 확인해 주세요.|Pierścień nie jest połączony. Sprawdź połączenie w ustawieniach.
반지 연결·준비가 완료된 후 측정해 주세요.\n잠시 후 다시 시도해 주세요.|Poczekaj, aż pierścień się połączy i będzie gotowy, a potem spróbuj ponownie.
산소포화도 측정 중…\n약 20~40초 걸려요.\n손가락을 움직이지 마세요.|Trwa pomiar saturacji… Nie ruszaj palcem przez około 20–40 sekund.
심박수 측정 중…\n약 10~30초 걸려요.\n손가락을 움직이지 마세요.|Trwa pomiar tętna… Nie ruszaj palcem przez około 10–30 sekund.
스트레스 측정 중…\n약 20~40초 걸려요.\n손가락을 움직이지 마세요.|Trwa pomiar stresu… Nie ruszaj palcem przez około 20–40 sekund.
스트레스 측정 중…\n약 20~60초 걸릴 수 있어요.\n반지를 꽉 끼우고 손가락을 움직이지 마세요.|Trwa pomiar stresu… Upewnij się, że pierścień dobrze przylega, i nie ruszaj palcem przez około 20–60 sekund.
측정 중 문제가 발생했어요.\n잠시 후 다시 시도해 주세요.|Nie udało się zakończyć pomiaru. Spróbuj ponownie za chwilę.
심박수 자동 측정 간격|Odstęp między automatycznymi pomiarami tętna
기본값 60분|Domyślnie: 60 min
기본 60분 (장치 확인 전)|Domyślnie: 60 min (jeszcze niepotwierdzone)
60분 고정 (장치 확인 전)|Stały odstęp: 60 min (jeszcze niepotwierdzony)
걸음수 · 수면 · 활동|Kroki, sen i aktywność
제공 SDK의 해당 항목 켜기/끄기 설정 명세가 없어 변경하지 않습니다.|Pierścień nie pozwala włączać ani wyłączać tych funkcji.
장치 설정 다시 읽기|Wczytaj ponownie ustawienia pierścienia
스마트링 연결을 확인하거나 다른 작업이 끝난 뒤 다시 시도해 주세요.|Sprawdź, czy pierścień jest połączony, lub poczekaj na zakończenie bieżącej operacji.
스마트링 연결이 바뀌었습니다. 다시 시도해 주세요.|Połączenie z pierścieniem uległo zmianie. Spróbuj ponownie.
스마트링이 요청한 설정을 적용하지 않았습니다. 장치 설정을 다시 읽어 주세요.|Pierścień nie zastosował zmiany. Wczytaj ponownie jego ustawienia.
묵주기도|Różaniec
반지로 기도 단수를 기록하세요.|Licz dziesiątki różańca za pomocą pierścienia.
묵주기도 단수기도|Módl się na różańcu i licz dziesiątki.
가톨릭정보|Materiały katolickie
가톨릭 정보|Materiały katolickie
매일미사·성경·성가 등 모아보기|Msza święta na dziś, Pismo Święte i pieśni
오늘의 신비|Dzisiejsze tajemnice różańca
오늘의 묵상과 성경 구절|Dzisiejsze rozważania i słowo Boże
오늘의 묵상|Dzisiejsze rozważanie
기도 기록|Historia modlitwy
묵주기도 통계와 기록|Historia i statystyki różańca
묵주기도 통계|Statystyki różańca
단|dziesiątki
봉헌하기|Ofiaruj modlitwy
WYD 봉헌하기|Ofiaruj modlitwy w intencji ŚDM
취소|Anuluj
기도 기록을 먼저 마쳐 주세요.|Najpierw zakończ zapis modlitwy.
봉헌할 기도 기록이 없습니다.\n기도를 기록한 뒤 다시 시도해 주세요.|Nie ma jeszcze modlitw do ofiarowania. Najpierw zapisz modlitwę.
봉헌 처리에 실패했습니다. 다시 시도해 주세요.|Nie udało się przesłać ofiarowanej modlitwy. Spróbuj ponownie.
봉헌 처리 중 오류가 발생했습니다.|Nie udało się przesłać ofiarowanej modlitwy.
스마트링 연결 후 기록을 시작해 주세요.|Połącz pierścień przed rozpoczęciem zapisu.
기록을 중단하시려면 클릭하세요.|Dotknij, aby zakończyć zapis.
기록을 시작하시려면 클릭하세요.|Dotknij, aby rozpocząć zapis.
매일미사|Msza święta na dziś
오늘의 전례와 복음|Dzisiejsza liturgia i Ewangelia
가톨릭 성경|Pismo Święte
한국천주교회 공식 성경|Oficjalne Pismo Święte Kościoła katolickiego w Korei (po koreańsku)
가톨릭 성가|Katolickie pieśni
전례 성가 모음|Zbiór pieśni liturgicznych
기도 · 묵상|Modlitwa i rozważanie
기도문|Modlitwy
교회 기도문 모음|Zbiór modlitw katolickich
거룩한 독서|Lektura duchowa
영성 독서 플레이리스트|Lista odtwarzania: lektura duchowa
미디어 · 커뮤니티|Media i społeczność
평화방송(PBC)|Peace Broadcasting (PBC)
가톨릭 공영방송|Katolicki nadawca
세계 청년의 날 커뮤니티|Społeczność Światowych Dni Młodzieży
매일미사·성경·성가·기도문을 한곳에서|Msza święta na dziś, Pismo Święte, pieśni i modlitwy w jednym miejscu
WYD 커뮤니티|Społeczność ŚDM
WYD 커뮤니티 기능은 준비 중입니다.|Społeczność ŚDM będzie wkrótce dostępna.
연결된 반지의 버전을 확인하는 중입니다.|Trwa sprawdzanie oprogramowania pierścienia…
반지 버전 확인 중|Sprawdzanie oprogramowania pierścienia
반지 업데이트|Aktualizacja pierścienia
공식 업데이트 확인|Sprawdź dostępność oficjalnej aktualizacji
공식 펌웨어를 확인하고 있어요.|Sprawdzanie oficjalnego oprogramowania…
설치할 새 버전이 있어요.|Dostępna jest nowa wersja do zainstalowania.
이 반지는 최신 버전이에요.|Twój pierścień ma najnowszą wersję oprogramowania.
공식 펌웨어를 내려받고 확인하고 있어요.|Pobieranie i sprawdzanie oficjalnego oprogramowania…
반지에 펌웨어를 전송하고 있어요.|Przesyłanie oprogramowania do pierścienia…
반지가 다시 연결되면 설치된 버전을 확인해요.|Gdy pierścień ponownie się połączy, sprawdzimy zainstalowaną wersję.
새 펌웨어 버전을 확인했어요.|Potwierdzono, że na pierścieniu jest już nowa wersja oprogramowania.
업데이트를 확인하지 못했어요. 연결과 공식 펌웨어 정보를 확인해 주세요.|Nie udało się sprawdzić dostępności aktualizacji. Sprawdź połączenie i informacje producenta o oprogramowaniu.
설치 결과를 확인하지 못했어요. 반지를 다시 연결한 후 버전을 확인해 주세요. 다시 설치하지 마세요.|Nie udało się potwierdzić instalacji. Połącz pierścień ponownie i sprawdź zainstalowaną wersję. Nie instaluj aktualizacji ponownie.
다른 반지 작업이 끝나면 다시 시도해 주세요.|Spróbuj ponownie, gdy pierścień zakończy bieżącą operację.
이 앱에는 이 기기에 필요한 업데이트 모듈이 없어요.|Ta aplikacja nie zawiera modułu potrzebnego do aktualizacji tego urządzenia.
업데이트하려면 반지 배터리가 50% 이상이어야 해요.|Przed aktualizacją naładuj pierścień do co najmniej 50%.
설치를 시작한 후에는 취소할 수 없어요. 앱을 열어 두고 반지를 휴대폰 가까이에 두세요.|Po rozpoczęciu instalacji nie można jej anulować. Nie zamykaj aplikacji i trzymaj pierścień blisko telefonu.
설치할 버전|Wersja do zainstalowania
설치된 버전 확인|Sprawdź zainstalowaną wersję
설치 전 확인|Przed instalacją
설치가 거부되었어요. 반지 상태와 업데이트 모듈을 확인해 주세요.|Instalacja została odrzucona. Sprawdź stan pierścienia i moduł aktualizacji.
반지 소프트웨어|Oprogramowanie pierścienia
이 반지에 설치할 더 최신의 공식 업데이트가 없어요.|Dla tego pierścienia nie ma nowszej oficjalnej aktualizacji.
설치 결과가 확인되기 전에는 반지의 다른 기능을 사용할 수 없어요. 버전 확인이 계속 실패하면 고객지원에 문의해 주세요.|Pozostałe funkcje pierścienia są niedostępne do czasu potwierdzenia wyniku instalacji. Jeśli nadal nie możesz sprawdzić wersji, skontaktuj się z pomocą techniczną.
제조사 서버에는 반지 모델명만 보내요. 건강 기록은 보내지 않아요.|Na serwer producenta wysyłamy tylko nazwę modelu pierścienia. Nie przesyłamy danych o Twoim zdrowiu.
현재 펌웨어|Bieżąca wersja oprogramowania
하드웨어 리비전|Wersja sprzętu
업데이트 가능 여부 확인|Sprawdź dostępność aktualizacji
업데이트 설치|Zainstaluj aktualizację
반지 연결 설정|Ustawienia połączenia pierścienia
이 환경에서는 펌웨어 업데이트를 지원하지 않습니다.|W tym środowisku nie można aktualizować oprogramowania pierścienia.
반지를 연결한 뒤 다시 확인해 주세요.|Połącz pierścień i sprawdź ponownie.
이전 버전 확인을 마칠 때까지 기다려 주세요.|Poczekaj na zakończenie bieżącego sprawdzania.
반지 연결이 변경되었습니다. 다시 확인해 주세요.|Połączenie z pierścieniem uległo zmianie. Sprawdź ponownie.
반지 버전을 읽지 못했습니다. 연결을 확인한 뒤 다시 시도해 주세요.|Nie udało się odczytać wersji oprogramowania. Sprawdź połączenie i spróbuj ponownie.
반지가 필요한 버전 정보를 제공하지 않아 설치할 수 없습니다.|Pierścień nie przekazał danych o wersji potrzebnych do instalacji.
이 반지에 맞는 제조사 공식 업데이트를 확인하지 못해 설치할 수 없습니다.|Nie udało się potwierdzić dostępności oficjalnej aktualizacji producenta dla tego pierścienia.
반지를 연결한 뒤 버전을 확인할 수 있습니다.|Połącz pierścień, aby sprawdzić wersję oprogramowania.
연결된 반지의 버전과 업데이트 가능 여부를 확인해 주세요.|Tutaj sprawdzisz wersję oprogramowania pierścienia i dostępne aktualizacje.
문서를 불러오지 못했습니다.|Nie udało się otworzyć dokumentu.
공식 문서는 한국어로 제공됩니다.|Oficjalny dokument jest dostępny po koreańsku.
문의 이메일|Adres e-mail pomocy
이메일 보내기|Wyślij e-mail
서비스 이용·기기 연결·개인정보 등 문의 사항이 있으시면 아래 이메일로 연락해 주세요.|Napisz do nas, jeśli masz pytania o aplikację, połączenie pierścienia lub prywatność.
앱에 대한 상세 정보는 준비 중입니다.|Więcej informacji o aplikacji pojawi się wkrótce.
버그 신고 양식은 준비 중입니다.|Formularz zgłaszania problemów będzie dostępny wkrótce.
제목|Temat
상세 내용|Szczegóły
추후 입력 가능|Jeszcze niedostępne
제출 (준비 중)|Wyślij (wkrótce dostępne)
내용을 준비 중입니다.\n추후 업데이트될 예정이에요.|Treść pojawi się wkrótce.
수면 데이터를 불러오지 못했습니다. 다시 시도해 주세요.|Nie udało się wczytać danych o śnie. Spróbuj ponownie.
(충분한 데이터가 모이지 않았습니다.)|(Nie ma jeszcze wystarczających danych.)
시작하기|Zacznij
스마트링을 연결하고\n묵주기도와 건강 관리를 시작하세요|Połącz pierścień, aby śledzić dane zdrowotne i modlić się na różańcu.
설정 탭에서 기기를 연결할 수 있습니다.|Pierścień możesz połączyć w ustawieniach.
앱으로 이동|Otwórz aplikację
묵주와 건강을 함께하는 스마트링|Inteligentny pierścień do różańca i monitorowania zdrowia
월요일|poniedziałek
화요일|wtorek
수요일|środa
목요일|czwartek
금요일|piątek
토요일|sobota
일요일|niedziela
월|pon.
화|wt.
수|śr.
목|czw.
금|pt.
토|sob.
일|niedz.
환희의 신비|Tajemnice radosne
고통의 신비|Tajemnice bolesne
영광의 신비|Tajemnice chwalebne
빛의 신비|Tajemnice światła
기쁨과 감사의 묵상|Rozważanie o radości i wdzięczności
사랑과 헌신의 묵상|Rozważanie o miłości i oddaniu
부활과 희망의 묵상|Rozważanie o zmartwychwstaniu i nadziei
공개와 소명의 묵상|Rozważanie o działalności Jezusa i naszym powołaniu
천사의 전언|Zwiastowanie Najświętszej Maryi Pannie
엘리사벳 방문|Nawiedzenie św. Elżbiety
예수님의 탄생|Narodzenie Jezusa
성전 봉헌|Ofiarowanie Jezusa w świątyni
성전에서 찾으신 예수님|Odnalezienie Jezusa w świątyni
겟세마니의 기도|Modlitwa Jezusa w Ogrójcu
채찍에 맞으심|Biczowanie Jezusa
가시관 쓰심|Cierniem ukoronowanie Jezusa
십자가를 지심|Dźwiganie krzyża przez Jezusa
십자가상에서 돌아가심|Ukrzyżowanie i śmierć Jezusa
부활|Zmartwychwstanie Jezusa
승천|Wniebowstąpienie Jezusa
성령 강림|Zesłanie Ducha Świętego
성모 승천|Wniebowzięcie Maryi
성모 대관|Ukoronowanie Maryi
세례|Chrzest Jezusa
가나 혼잔|Wesele w Kanie Galilejskiej
가나 혼인 잔치|Wesele w Kanie Galilejskiej
하느님 나라 선포|Głoszenie królestwa Bożego
거룩한 변모|Przemienienie Pańskie
마지막 만찬|Ostatnia Wieczerza
성모 마리아께서 하느님의 뜻을 겸손히 받아들이신 순간을 묵상합니다. 오늘도 주님의 초대에 “fiat(그렇게 하시옵소서)”로 응해 봅시다.|Maryja odpowiada na Boże wezwanie z ufnością. Zastanówmy się, gdzie dziś możemy odpowiedzieć podobnym „tak”.
“내 영혼이 주님을 찬송하며, 내 마음이 내 구주 안에서 기뻐 떨치네.” 이웃을 찾아가는 사랑과 기쁨을 나누는 마음을 기릅니다.|Maryja cieszy się bliskością Boga i idzie do Elżbiety. Pomyślmy, komu dziś możemy okazać życzliwość przez odwiedziny lub rozmowę.
겸손한 구유에서 태어나신 주님. 고요한 밤, 목자들에게 전해진 기쁜 소식처럼 오늘 하루에도 평화를 전하는 사람이 되어 봅시다.|Jezus rodzi się w prostym żłobie. Radość pasterzy zachęca nas, by dziś dzielić się z innymi pokojem i otuchą.
시므온과 안나의 눈으로 주님을 바라보듯, 일상 속 작은 순간에서도 하느님의 임재를 발견해 봅시다.|Symeon i Anna rozpoznają Pana. Prośmy o uważność, by dostrzegać obecność Boga w drobnych sprawach codzienności.
“왜 저를 찾으셨나요?” — 아버지 일을 하는 예수님. 우리도 오늘 하루를 하느님 뜻 안에서 살아가기를 구합니다.|W świątyni widać, jak ważna jest dla Jezusa więź z Ojcem. Pomyślmy, gdzie dziś możemy zrobić miejsce na wolę Boga.
“내 마음은 슬픔에 죽게 되었으니, 깨어 있어 함께 기도합시다.” 고통 앞에서도 하느님과 동행하는 기도의 힘을 묵상합니다.|W Ogrójcu Jezus szuka w modlitwie bliskości Ojca i pragnie obecności przyjaciół. My też możemy powierzyć Bogu nasze trudności.
고통을 받으시며도 사랑을 포기하지 않으신 주님. 오늘 겪는 작은 고난도 사랑 안에 봉헌해 봅시다.|Jezus nie przestaje kochać pomimo cierpienia. Z miłością powierzmy Mu także drobne trudy tego dnia.
조롱과 고통 속에서도 참으신 주님. 우리도 받은 상처를 치유하며, 타인을 판단하지 않는 마음을 구합니다.|Jezus znosi drwiny i ból. Prośmy o uzdrowienie naszych ran i o serce, które nie osądza innych pochopnie.
우리 죄를 대신 짊어지신 사랑. 오늘의 짐을 주님께 맡기고, 이웃의 짐을 함께 나누어 봅시다.|Z miłości Jezus bierze na siebie ciężar naszego grzechu. Powierzmy Mu to, co nas obciąża, i pomóżmy innym nieść ich ciężary.
“다 이루어졌다.” — 완성된 사랑. 하루의 끝, 모든 것을 하느님께 맡기는 신뢰를 기릅니다.|Na krzyżu widzimy, jak daleko sięga miłość Jezusa. Wieczorem powierzmy Bogu także to, czego dziś nie udało nam się dokończyć.
무덤이 비어 있음 — 죽음을 이기신 주님. 오늘도 절망 너머의 희망을 품고 살아갑니다.|Pusty grób przypomina, że śmierć nie ma ostatniego słowa. Jaką nadzieję możemy dziś zabrać ze sobą?
“내가 세상 끝날까지 너희와 함께 있겠다.” 혼자가 아님을 기억하며 하루를 시작합니다.|Wniebowstąpienie nie oznacza, że Jezus nas zostawia. Rozpocznijmy dzień z ufnością, że pozostaje blisko.
불과 같은 성령, 담대한 증거. 오늘 필요한 용기와 지혜를 성령께 구합니다.|Duch Święty daje uczniom odwagę do dawania świadectwa. Prośmy Go o mądrość i o odwagę potrzebną nam dzisiaj.
찬미와 감사로 하느님을 높이신 성모님. 작은 일상 속에서도 감사의 기도를 이어갑니다.|Maryja wielbi Boga z wdzięcznością. Znajdźmy dziś powód do modlitwy dziękczynnej także w małych chwilach.
모든 성도의 어머니 되신 성모님. 오늘 하루, 성모님의 중보 아래 우리 가족과 이웃을 봉헌합니다.|Maryja jest Matką wierzących. Powierzmy dziś Jej wstawiennictwu nasze rodziny i ludzi, którzy żyją obok nas.
“이는 내 사랑하는 아들.” — 하느님의 사랑 안에서 우리 정체성을 묵상합니다.|W chrzcie Jezusa odsłania się Jego szczególna więź z Ojcem. Zastanówmy się, co miłość Boga znaczy dla naszego życia.
필요한 이들의 간구에 응하신 주님. 오늘도 이웃의 필요에 관심을 기울여 봅시다.|W Kanie Jezus dostrzega potrzeby ludzi. Zwróćmy dziś uwagę na kogoś, kto może potrzebować naszej pomocy.
“회개하고 복음을 믿으라.” 하루를 새로 시작하는 회개와 소망을 품습니다.|Dobra Nowina Jezusa otwiera drogę do nawrócenia i daje nadzieję. Pomyślmy, w czym możemy dziś zacząć od nowa.
빛 가운데 드러나신 주님의 영광. 어두운 순간에도 빛을 잃지 않도록 믿음을 구합니다.|W Przemienieniu objawia się chwała Jezusa. Prośmy o wiarę, by nie tracić z oczu tego światła także w trudnych chwilach.
사랑의 성찬, 우리와 함께 하시는 주님. 나눔과 섬김으로 그 사랑을 이어갑니다.|W Eucharystii Pan pozostaje przy nas z miłością. Nieśmy tę miłość dalej, dzieląc się i służąc innym.
평균 심박수|Średnie tętno
수면 중 심박수|Tętno podczas snu
안정 시 심박수|Tętno spoczynkowe
평균 걸음수|Średnia liczba kroków
목표 대비|Realizacja celu
하루 간|Średnia dzienna
변동폭|Zakres wahań
총 수면 시간|Łączny czas snu
깸 횟수|Wybudzenia
취침 규칙성|Regularność pory snu
아직 데이터가 조금 더 모여야\n심박 메시지를 드릴 수 있어요.|Do pokazania trendu tętna potrzeba więcej pomiarów.
산소포화도가 미세하게 떨어진 상태예요.|Saturacja była nieco niższa niż zwykle.
수면 중 상태를 한 번 점검해보는 게 좋겠어요.|Dla porównania możesz sprawdzić odczyty podczas snu.
호흡과 산소 공급이 건강한 범위예요.|Saturacja mieściła się w twoim typowym zakresie.
지금의 생활 패턴을 잘 유지해보세요.|Możesz trzymać się swojego zwykłego rytmu.
산소포화도 변동폭이 큰 편입니다.|Saturacja wahała się bardziej niż zwykle.
안정이 필요할 수 있어요.|Krótka przerwa może ci dobrze zrobić.
호흡 리듬이 안정적으로 유지되고 있습니다.|Twoje wyniki utrzymywały się na podobnym poziomie.
호흡 리듬이 대체로 안정적입니다.|Wyniki były na ogół stabilne.
요즘 심박수가 평소보다 살짝 높게 나왔어요.|Ostatnio tętno było nieco wyższe niż zwykle.
몸이 조금 피곤한 건 아닌지, 오늘은 천천히 쉬어볼까요?|Jeśli czujesz zmęczenie, możesz dziś zwolnić tempo.
평균 심박수가 무난하게 유지되고 있어요.|Średnie tętno utrzymywało się na podobnym poziomie.
지금 페이스 그대로 가도 좋아요.|Możesz trzymać się swojego zwykłego tempa.
쉬고 있을 때 심박수가 평소보다 조금 높아요.|Tętno spoczynkowe było nieco wyższe niż zwykle.
잠깐 숨 고르고 쉬는 시간을 가져보면 좋겠어요.|Znajdź chwilę, by spokojnie odetchnąć i odpocząć.
안정 시 심박수가 평소처럼 잘 유지되고 있어요.|Tętno spoczynkowe było zbliżone do twoich zwykłych wartości.
몸이 차분한 상태예요.|Twoje wyniki utrzymywały się na podobnym poziomie.
어젯밤 수면 중 심박 패턴이 평소랑 조금 달랐어요.|Ostatniej nocy tętno podczas snu miało nieco inny przebieg niż zwykle.
오늘은 무리하지 말고, 몸 신호를 잘 들어봐 주세요.|Nie forsuj się dziś i zwróć uwagę na to, jak się czujesz.
자는 동안 심박수가 잘 내려갔어요.|Tętno obniżyło się podczas snu.
몸이 충분히 쉬었다는 신호예요.|Może to wskazywać na okres odpoczynku.
평소보다 활동량이 크게 적은 날이에요. (-30% 이하)|Dzisiejsza aktywność była o co najmniej 30% niższa niż zwykle.
오늘 활동량이 평소보다 줄었어요. (-10% ~ -30%)|Dzisiejsza aktywność była o 10–30% niższa niż zwykle.
평소와 비슷한 활동량이에요. (±10% 이내)|Aktywność była zbliżona do zwykłej (różnica do 10%).
평소보다 많이 움직였어요!\n활동량이 증가했습니다. (+10% 이상)|Dzisiejsza aktywność była o co najmniej 10% wyższa niż zwykle.
달성률이 낮습니다.\n컨디션이 좋지 않았을 수 있어요. (60% 미만)|Dzisiaj udało się zrealizować mniej niż 60% celu aktywności.
오늘 활동 목표를 달성했어요! (100% 이상)\n수고 많았어요.|Dzisiejszy cel aktywności osiągnięty. Brawo!
평소보다 수면시간이 줄었어요.|Twój sen trwał krócej niż zwykle.
컨디션에 영향을 줄 수 있습니다.|Możesz dziś odczuć tę różnicę.
총수면시간이 충분해요.|Sen trwał długo.
오늘 컨디션이 좋을 가능성이 높아요.|Możesz dziś poczuć większe odprężenie.
총수면시간이 평소와 비슷해요.|Czas snu był podobny jak zwykle.
밤에 깨는 횟수가 늘었어요.|W nocy zdarzało ci się budzić częściej niż zwykle.
수면 안정성이 떨어진 신호입니다.|Sen mógł być bardziej przerywany.
평소보다 뒤척임이 조금 많았어요.|Sen był nieco bardziej niespokojny niż zwykle.
밤 동안 거의 깨지 않으셨어요.|Rzadko zdarzało ci się budzić w nocy.
깊고 안정적인 수면이었어요.|Sen był głęboki i spokojny.
취침 시간이 불규칙해지고 있어요.|Pora zasypiania staje się mniej regularna.
취침 패턴이 잘 유지되고 있어요.|Pora zasypiania pozostaje regularna.
야간 HRV|Nocna zmienność rytmu serca (HRV)
메시지를 불러오고 있어요...|Wczytywanie analizy…
메시지를 불러오지 못했어요.|Nie udało się wczytać analizy.
잠시 후 다시 확인해 주세요.|Sprawdź ponownie za chwilę.
조금 더 모이면 알려드릴게요.|Gdy zbierze się więcej danych, zobaczysz tu ich analizę.
(알 수 없음)|(Nieznane)
홈|Strona główna
요약|Przegląd
건강 상태|Stan zdrowia
상태|Stan
알림|Powiadomienia
알림이 없습니다.|Brak powiadomień.
미확인 알림|Nieprzeczytane powiadomienia
건|pozycje
기관 연결|Opieka
보호자/기관 연결|Opiekunowie i instytucje
담당 생활지원사와 보호자 연결 정보를 표시합니다.|Tutaj znajdziesz dane kontaktowe pracownika opieki i osoby, która się tobą opiekuje.
기기 상태|Stan urządzenia
반지 상태|Stan pierścienia
배터리, 연결 상태, 펌웨어 버전을 표시합니다.|Sprawdź stan baterii, połączenie i wersję oprogramowania.
컨디션 점검|Jak się czujesz?
재연결 중|Ponowne łączenie
연결 확인|Sprawdź połączenie
트렌드|Trendy
긴급 연락|Kontakty alarmowe
묵주기도 화면에서 손가락을 두드리며 기도하시면, 오늘의 묵상을 마음에 새기는 시간이 됩니다.|Podczas modlitwy różańcowej dotykaj, aby liczyć dziesiątki, i zatrzymaj się na chwilę przy dzisiejszej tajemnicy.
오늘의 심박 메시지|Twoje tętno dzisiaj
오늘의 건강 메세지|Twoje dzisiejsze dane zdrowotne
평균 총 수면시간|Średni łączny czas snu
평균 깸 시간|Średni czas czuwania
평균 얕은수면시간|Średni czas snu płytkiego
평균 렘수면 시간|Średni czas snu REM
평균 깊은수면시간|Średni czas snu głębokiego
유효한 측정값을 받지 못했습니다.|Nie odebrano prawidłowego wyniku pomiaru.
지원하지 않는 측정입니다.|Ten pomiar nie jest obsługiwany.
어젯밤 회복 데이터가 아직 없어요.\n수면 후 다시 확인보면 좋아요.|Brakuje danych o regeneracji z ostatniej nocy. Sprawdź ponownie po kolejnym śnie.
지난 2주 평균과 비교할 HRV 데이터가 아직 없어요.|Brakuje danych o HRV do porównania ze średnią z ostatnich 14 dni.
최근 2주 평균보다 회복 여력이 조금 떨어졌어요.|Wskaźnik regeneracji był nieco niższy od średniej z ostatnich 14 dni.
잠깐 쉬어가도 괜찮아요.|Możesz zrobić krótką przerwę.
스트레스 반응이 무난하게 조절되고 있어요.|Wyniki pomiarów stresu były stabilne.
지금 리듬 그대로 가도 좋아요.|Możesz trzymać się swojego zwykłego rytmu.
휴식이 잘 받아들여지고 있어요.|Odpoczynek wydaje się przynosić korzyści.
회복력이 올라가는 중이에요.|Wskaźnik regeneracji rośnie.
어젯밤 회복이 평소보다 낮았어요.|Ostatniej nocy wskaźnik regeneracji był niższy niż zwykle.
오늘은 가볍게 움직이는 게 좋아요.|Możesz dziś wybrać lżejszą aktywność.
회복 지표가 며칠째 내려가고 있어요.|Wskaźnik regeneracji spada od kilku dni.
수면·휴식 패턴을 한번 점검해볼까요?|Warto przyjrzeć się swoim nawykom snu i odpoczynku.
어제보다 회복 지표가 조금 낮아졌어요.|Wskaźnik regeneracji jest nieco niższy niż wczoraj.
오늘은 무리하지 않는 게 좋겠어요.|Możesz dziś trochę zwolnić.
회복 신호가 좋아 보여요.|Wskaźnik regeneracji wzrósł.
오늘 컨디션을 기대해도 괜찮아요.|Możesz dziś poczuć więcej sił po odpoczynku.
어젯밤 회복이 평소랑 비슷해요.|Ostatniej nocy wskaźnik regeneracji był zbliżony do typowego wyniku.
지금 생활 패턴을 유지해보세요.|Możesz trzymać się swojego zwykłego rytmu dnia.
이번 주|Ten tydzień
이번 달|Ten miesiąc
최근 3개월|Ostatnie trzy miesiące
평소보다 낮은 편이라 몸이 편안했을 수 있어요.|Wynik był niższy niż zwykle. Może mieć to związek z odpoczynkiem.
무난하게 유지되고 있어요.|Wyniki utrzymywały się na podobnym poziomie.
조금 활발한 편이에요. 충분히 쉬어주세요.|Wynik był nieco wyższy. Znajdź czas na odpoczynek.
평소보다 높은 편이라 오늘은 천천히 쉬어볼까요?|Wynik był wyższy niż zwykle. Możesz dziś trochę zwolnić.
휴식이 잘 된 순간이에요.|Być może był to czas odpoczynku.
몸이 차분해진 구간이 있었어요.|Przez pewien czas wyniki były niższe.
활동이나 긴장이 있었을 수 있어요.|Wpływ mogły mieć ruch lub napięcie.
가벼운 운동이나 스트레스 때 흔히 나오는 수준이에요.|Takie wyniki mogą się pojawiać przy lekkiej aktywności lub stresie.
크게 벗어나지 않은 범위예요.|Wynik był zbliżony do Twojego typowego zakresu.
조금만 더 움직여볼까요?|Trochę więcej ruchu przybliży cię do celu.
아주 활발하게 움직인 하루였어요.|Dzisiaj było dużo ruchu.
미사 · 말씀|Msza święta i słowo Boże
확인|Potwierdź
동의|Wyrażam zgodę
수락|Zaakceptuj
이전 날|Poprzedni dzień
다음 날|Następny dzień
''';

const plPatterns = r'''
{1}: average {2} bpm|{1}: średnio {2} ud./min
{1}: lowest {2} bpm|{1}: minimum {2} ud./min
{1}: highest {2} bpm|{1}: maksimum {2} ud./min
{1}: no heart rate data yet.|{1}: Brak pomiarów tętna.
You reached about {1}% of your goal today.|Dziś osiągnięto około {1}% celu.
You reached about {1}% of your goal today!|Dziś osiągnięto około {1}% celu!
Couldn’t open email. Write to {1} directly.|Nie można otworzyć aplikacji pocztowej. Napisz na {1}.
{1}:00|{1}:00
Goal: {1} steps|Cel: {1} kroków
Couldn’t disconnect the ring.|Nie udało się rozłączyć pierścienia.
Couldn’t load the data.|Nie udało się wczytać danych.
Automatic interval: {1} min|Automatyczny pomiar co {1} min
{1} min|{1} min
{1} min ago|{1} min temu
{1} h ago|{1} godz. temu
{1} h {2} min ago|{1} godz. {2} min temu
Yesterday|Wczoraj
{1} days ago|{1} dni temu
{1} h {2} min|{1} godz. {2} min
Average: {1} h {2} min|Średnio: {1} godz. {2} min
Bedtime {1} · Wake-up {2}|Zaśnięcie {1} · Pobudka {2}
Charging · {1}|Ładowanie · {1}
Reconnecting to {1}…|Ponowne łączenie z {1}…
Connected to {1}|Połączono z {1}
{1}\nPlease wait a moment.|{1}\nPoczekaj chwilę.
Heart rate: {1}|Tętno: {1}
Blood oxygen: {1}|Natlenienie krwi: {1}
Ring-estimated stress score: {1} pts|Wskaźnik stresu z pierścienia: {1} pkt
Version {1} ({2})|Wersja {1} ({2})
1 decade|1 dziesiątka
{1} decades|{1} dziesiątek
Offer your {1} for World Youth Day Seoul 2027?|Czy ofiarować {1} na Światowe Dni Młodzieży w Seulu w 2027 roku?
Your offering of {1} was sent. Thank you.|Przesłano ofiarowanie: {1}. Dziękujemy.
Five reflections: {1}|Pięć rozważań: {1}
Focus on reflection {1} today.|Dziś skup się na rozważaniu nr {1}.
''';
