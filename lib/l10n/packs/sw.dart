const swMessages = r'''
목표 편집|Hariri malengo
일일 활동 목표|Malengo ya shughuli za kila siku
저장|Hifadhi
정수를 입력해 주세요 ({min}~{max}).|Weka namba kamili kuanzia {min} hadi {max}.
{min}~{max} km를 소수 둘째 자리까지 입력해 주세요.|Weka km {min} hadi {max} kwa hadi tarakimu mbili baada ya alama ya desimali.
목표를 저장하지 못했어요.|Imeshindikana kuhifadhi malengo yako.
측정 데이터|Vipimo vilivyorekodiwa
다음 {slot}에는 이전과 비슷한 조건에서 재보세요.|Kwa kipimo kijacho cha {slot}, jaribu kupima katika hali zinazofanana.
다음 {slot} 측정에 당시 하던 일을 같이 기록해 보세요.|Unapopima tena wakati wa {slot}, andika pia ulichokuwa ukifanya.
3일 연속 {slot} 산소포화도가 이전보다 높았어요.|Matokeo ya oksijeni kwenye damu wakati wa {slot} yalikuwa juu kuliko kawaida kwa siku 3 mfululizo.
3일 연속 {slot} 산소포화도가 이전보다 낮았어요.|Matokeo ya oksijeni kwenye damu wakati wa {slot} yalikuwa chini kuliko kawaida kwa siku 3 mfululizo.
최근 3일 평균 {value} · 차이 {diff} · {n}회|Wastani wa siku 3: {value} · Tofauti: {diff} · Vipimo: {n}
수면 인사이트|Muhtasari wa usingizi
활동 인사이트|Muhtasari wa shughuli
{h}시간 {m}분|Saa {h} na dakika {m}
{n}걸음|Hatua {n}
이전 기록보다 {value} 적었어요.|Thamani iliyorekodiwa ilikuwa chini ya kawaida kwa {value}.
이전 기록보다 {value} 많았어요.|Thamani iliyorekodiwa ilikuwa juu kuliko kawaida kwa {value}.
비교할 야간 수면 기록이 없어요.|Hakuna rekodi ya usingizi wa usiku ya kulinganisha.
비교할 하루 걸음 기록이 없어요.|Hakuna jumla ya hatua za siku ya kulinganisha.
이 날짜에 기록된 {value}|Kilichorekodiwa tarehe hii: {value}
비교에 사용할 앞선 기록이 더 필요해요.|Rekodi zaidi za siku zilizopita zinahitajika ili kulinganisha.
최근 14일 중 비교 가능 {n}일 · 최소 5일 필요|Siku zinazoweza kulinganishwa kati ya 14 zilizopita: {n} · Zinahitajika angalau 5
선택 기록 {value} · 이전 {n}일 중앙값 {baseline}|Rekodi uliyochagua: {value} · Thamani ya kati ya siku {n} zilizopita: {baseline}
다음 취침 계획을 잡을 때 평소 수면 시간과 다음 기상 시각을 함께 참고해 보세요.|Unapopanga muda wa kulala, zingatia muda unaolala kwa kawaida na saa unayotaka kuamka.
잠든 시각과 일어난 시각을 함께 보면 어느 쪽이 달라졌는지 확인할 수 있어요.|Linganisha saa uliyolala na saa uliyoamka ili kuona ni ipi iliyobadilika.
비슷한 일정의 하루를 골라 날짜별 걸음수를 비교해 보세요.|Chagua siku yenye ratiba inayofanana, kisha linganisha jumla ya hatua za kila siku.
언어|Lugha
시스템 설정 따르기|Tumia mipangilio ya kifaa
휴대폰의 앱 언어 또는 시스템 언어를 사용합니다.|Inatumia lugha iliyowekwa kwa programu hii au kwenye simu yako.
언어 설정을 저장하지 못했습니다.|Hatukuweza kuhifadhi lugha uliyochagua.
가톨릭|Imani ya Kikatoliki
헬스케어|Afya
설정|Mipangilio
시스템 설정|Mipangilio ya mfumo
개인정보 처리방침|Sera ya faragha
서비스 이용약관|Masharti ya matumizi
문의하기|Wasiliana nasi
앱 정보|Kuhusu programu
버그 신고|Ripoti tatizo
건강 모니터링 설정|Ufuatiliaji wa afya
배터리·충전 알림|Arifa za betri na kuchaji
Apple 건강|Apple Health
펌웨어 업데이트|Sasisho la programu ya ndani ya pete
측정 범위|Kiwango cha chini na cha juu
일별 측정 범위|Viwango vya kila siku
주별 측정 범위|Viwango vya kila wiki
이전 측정|Kipimo kilichotangulia
다음 측정|Kipimo kinachofuata
기록된 밤 평균|Wastani kwa kila usiku uliorekodiwa
이전 수면 구간|Kipindi kilichotangulia cha usingizi
다음 수면 구간|Kipindi kinachofuata cha usingizi
{time}에 일어났어요|Uliamka saa {time}.
MAC 주소|Anwani ya MAC
수면 단계|Hatua za usingizi
최근 측정|Kipimo cha mwisho
심박 인사이트|Mabadiliko ya mapigo ya moyo
혈중산소 인사이트|Mabadiliko ya oksijeni kwenye damu
점|pointi
%p|pointi za asilimia
링 추정 점수|Alama iliyokadiriwa na pete
링 추정 스트레스 점수|Alama ya msongo iliyokadiriwa na pete
{slot} 평균이 내 이전 기록보다 {diff} 높았어요.|Wastani wako wa {slot} ulikuwa juu kwa {diff} kuliko kawaida yako katika muda huo.
{slot} 평균이 내 이전 기록보다 {diff} 낮았어요.|Wastani wako wa {slot} ulikuwa chini kwa {diff} kuliko kawaida yako katika muda huo.
선택일 평균 {value} · 측정 {n}회|Siku uliyochagua: wastani {value} · Vipimo: {n}
같은 시간대 {days}일의 중앙값 {value} · 측정 {n}회|Thamani ya kati ya wastani wa siku {days} zilizopita kwa muda huo: {value} · Vipimo: {n}
기록한 {days}일 모두 {late} 평균이 더 높았어요.|Wastani wa {late} ulikuwa juu zaidi katika siku zote {days} zilizolinganishwa.
기록한 {days}일 모두 {late} 평균이 더 낮았어요.|Wastani wa {late} ulikuwa chini zaidi katika siku zote {days} zilizolinganishwa.
{days}일 중 {n}일, {late} 평균이 더 높았어요.|Kati ya siku {days} zilizolinganishwa, wastani wa {late} ulikuwa juu zaidi katika siku {n}.
{days}일 중 {n}일, {late} 평균이 더 낮았어요.|Kati ya siku {days} zilizolinganishwa, wastani wa {late} ulikuwa chini zaidi katika siku {n}.
날짜별 차이의 중앙값 {diff} · 측정 {n}회|Thamani ya kati ya tofauti za siku zilizolinganishwa: {diff} · Vipimo: {n}
비교 기록 {dates}|Rekodi zilizolinganishwa: {dates}
앱 자동 측정|Vipimo vya kiotomatiki vya programu
직접 측정|Vipimo ulivyoanzisha
오전|Asubuhi
오후|Alasiri na jioni
측정 {n}회|Vipimo: {n}
이 기간의 측정 {n}회로 계산했어요.|Imekokotolewa kwa kutumia vipimo {n} vya kipindi hiki.
처음 관측된 시각|Kipimo cha kwanza kilirekodiwa
처음 관측된 기간|Kipindi cha kwanza kilichorekodiwa
측정 요약|Muhtasari wa vipimo
건강 지표|Viashiria vya afya
일상 기록|Rekodi za kila siku
기기 관리|Mipangilio ya kifaa
앱 관리|Mipangilio ya programu
건강 요약|Muhtasari wa afya
날짜 선택|Chagua tarehe
이전 달|Mwezi uliopita
다음 달|Mwezi unaofuata
닫기|Funga
스마트링이 연결된 뒤 다시 새로고침해 주세요.|Unganisha pete yako, kisha jaribu kuonyesha taarifa upya.
다른 스마트링 작업이 끝난 뒤 다시 새로고침해 주세요.|Subiri pete ikamilishe kazi inayoendelea, kisha jaribu tena.
스마트링 기록을 가져오지 못했습니다.|Hatukuweza kuleta rekodi za pete.
차트|Grafu
뒤로|Rudi
저장된 기록을 불러오지 못했어요.|Hatukuweza kufungua vipimo vilivyohifadhiwa.
기록된 현지 시각|Saa za eneo wakati rekodi ilipowekwa
이 날짜에 기록된 활동이 없어요.|Hakuna shughuli iliyorekodiwa tarehe hii.
이 날짜의 시간대별 활동 기록이 없어요.|Hakuna shughuli iliyorekodiwa kwa saa tarehe hii.
불러오는 중|Inapakia…
새로고침|Onyesha upya
기도 기록을 저장하지 못했습니다.|Hatukuweza kuhifadhi rekodi ya sala.
기록 시작|Anza kurekodi
기록 마치기|Maliza kurekodi
1단 추가|Ongeza fungu moja la Rozari
스마트링 연결|Unganisha pete yako
스마트링|Pete mahiri
연결하기|Unganisha
연결 끊기|Katisha muunganisho
스마트링 연결을 끊었습니다.|Muunganisho wa pete umekatishwa.
스마트링 검색 중|Inatafuta pete…
스마트링 연결 중|Inaunganisha pete yako…
연결 준비 중|Inaandaa muunganisho
이전 연결 정리가 끝나면 자동으로 연결해요.|Itaunganisha kiotomatiki muunganisho wa awali ukifungwa.
이전 연결을 정리하지 못했어요. 잠시 후 다시 시도해 주세요.|Muunganisho wa awali haukuweza kufungwa. Jaribu tena baada ya muda mfupi.
스마트링을 찾았어요|Pete imepatikana
탐색을 마쳤어요|Utafutaji umekamilika
주변 기기 탐색|Vifaa vilivyo karibu
스마트링 검색 오류|Tatizo wakati wa kutafuta pete
스마트링 검색이 끝났는지 확인하지 못했어요. 다시 탐색해 주세요.|Hatukuweza kuthibitisha kuwa utafutaji umekamilika. Tafuta tena.
주변 기기 UUID|UUID ya kifaa kilicho karibu
기기 ID|Kitambulisho cha kifaa
연결할 스마트링을 선택해 주세요|Chagua pete ya kuunganisha
탐색 중|Inatafuta…
다시 탐색|Tafuta tena
주변 스마트링을 찾고 있어요|Inatafuta pete zilizo karibu…
아직 발견된 스마트링이 없어요|Bado hakuna pete iliyopatikana.
최근 연결한 기기|Vifaa vilivyounganishwa karibuni
최근 연결된 기기|Vifaa vilivyounganishwa karibuni
연결됨|Imeunganishwa
연결된 스마트링|Pete iliyounganishwa
연결된 스마트링 없음|Hakuna pete iliyounganishwa
자동 재연결 대기|Inasubiri kuunganishwa tena
(이름 없음)|(Hakina jina)
유효한 기기 주소가 없습니다.|Kifaa hiki hakina anwani halali.
스마트링과 연결하고 있어요|Pete yako inaunganishwa…
반지가 가까이 있는지 확인한 뒤\n잠시만 기다려 주세요|Weka pete karibu, kisha subiri kidogo.
연결이 끝나면 건강 데이터를\n바로 확인할 수 있어요|Pete ikiunganishwa, utaweza kuona rekodi zako za afya.
로그아웃|Ondoka kwenye akaunti
알림 권한이 필요합니다. 설정에서 알림을 허용해 주세요.|Ruhusu arifa katika mipangilio ya simu yako.
블루투스를 켠 뒤 다시 검색해 주세요.|Washa Bluetooth, kisha tafuta tena.
설정에서 이 앱의 블루투스 권한을 허용해 주세요.|Ruhusu programu hii itumie Bluetooth katika Mipangilio.
이 기기는 블루투스 스마트링 연결을 지원하지 않습니다.|Kifaa hiki hakitumii Bluetooth kuunganisha pete mahiri.
블루투스가 준비되지 않았습니다. 다시 검색해 주세요.|Bluetooth bado haiko tayari. Tafuta tena.
스마트링 검색을 시작하지 못했어요. 블루투스 상태를 확인해 주세요.|Hatukuweza kuanza kutafuta pete. Angalia Bluetooth, kisha ujaribu tena.
설정에서 앱의 주변 기기 권한을 허용해 주세요.|Ruhusu programu ifikie vifaa vilivyo karibu katika Mipangilio.
스마트링 검색을 위해 위치 권한을 허용해 주세요.|Ruhusu ufikiaji wa eneo lako ili kutafuta pete.
블루투스·근처 기기 권한을 허용한 뒤 다시 시도해 주세요.|Ruhusu Bluetooth na ufikiaji wa vifaa vilivyo karibu, kisha ujaribu tena.
위치 서비스를 켜고 권한을 허용한 뒤 다시 시도해 주세요.|Washa huduma za eneo na utoe ruhusa, kisha ujaribu tena.
블루투스 탐색을 시작하지 못했어요. 권한 설정을 확인해 주세요.|Hatukuweza kutafuta vifaa. Angalia ruhusa za Bluetooth.
연결에 실패했습니다. 다시 시도해 주세요.|Hatukuweza kuunganisha pete. Jaribu tena.
연결에 실패했습니다. 다시 검색해 주세요.|Hatukuweza kuunganisha pete. Tafuta tena.
최신 데이터를 동기화하고 있습니다…|Inasawazisha rekodi za karibuni…
기기가 연결되지 않았습니다.\n연결 후 현재 데이터로 갱신됩니다.|Hakuna pete iliyounganishwa. Iunganishe ili kuona rekodi za karibuni.
심박수|Mapigo ya moyo
혈중 산소 포화도|Kiwango cha oksijeni kwenye damu
혈중산소포화도|Kiwango cha oksijeni kwenye damu
혈중산소|Oksijeni kwenye damu
산소포화도|Kiwango cha oksijeni kwenye damu
스트레스|Msongo wa mawazo
수면|Usingizi
활동|Shughuli
걸음수|Hatua
걸음|hatua
거리|Umbali
칼로리|Kalori
배터리|Betri
충전 중|Inachaji
배터리 조회 중…|Inakagua betri…
배터리 —|Betri: —
데이터 없음|Hakuna rekodi
측정 데이터 없음|Bado hakuna vipimo
수면 데이터 없음|Hakuna rekodi ya usingizi
지난 밤 수면 없음|Hakuna usingizi uliorekodiwa jana usiku
불러오기 오류|Hatukuweza kupakia rekodi
대기 중|Inasubiri…
방금 전|Sasa hivi
오늘|Leo
평균|Wastani
최소|Chini zaidi
최대|Juu zaidi
수면 점수|Alama ya usingizi
점수|pointi
얕은 수면|Usingizi mwepesi
렘 수면|Usingizi wa REM
깊은 수면|Usingizi mzito
깸|Ulikuwa macho
깨어|Macho
깊은|Mzito
얕은|Mwepesi
안정|Kawaida
주의|Tahadhari
경고|Onyo
위험|Hatari kubwa
심각|Kiwango cha hatari sana
80% 미만 주의|Chini ya 80%: tahadhari
80% 미만 · 주의|Chini ya 80%: tahadhari
90% 이상|Asilimia 90 au zaidi
1일|Siku 1
1주|Wiki 1
1개월|Mwezi 1
3개월|Miezi 3
측정하기|Pima
실시간 데이터|Vipimo vya moja kwa moja
측정이 끝날 때까지 손가락을 가만히 두세요.|Usisongeze kidole hadi kipimo kikamilike.
측정 중 받은 값|Thamani iliyopokelewa
동기화 대기 중|Inasubiri usawazishaji
동기화가 끝나면 자동으로 측정해요.|Kipimo kitaanza chenyewe usawazishaji ukikamilika.
동기화가 아직 진행 중이에요. 완료 후 다시 측정해 주세요.|Usawazishaji bado unaendelea. Jaribu kupima tena ukikamilika.
측정 준비 중|Kipimo kinatayarishwa
블루투스 연결됨 · 측정 준비 중|Bluetooth imeunganishwa · Kipimo kinatayarishwa
링이 준비되면 측정을 시작해요.|Kipimo kitaanza pete itakapokuwa tayari.
측정 중…|Inapima…
측정 완료|Kipimo kimekamilika
스마트링이 연결되어 있지 않아요.\n설정에서 반지 연결을 확인해 주세요.|Pete yako haijaunganishwa. Hakikisha imeunganishwa katika Mipangilio.
반지 연결·준비가 완료된 후 측정해 주세요.\n잠시 후 다시 시도해 주세요.|Subiri pete iunganishwe na iwe tayari, kisha ujaribu tena.
산소포화도 측정 중…\n약 20~40초 걸려요.\n손가락을 움직이지 마세요.|Inapima oksijeni kwenye damu… Usisogeze kidole kwa takriban sekunde 20–40.
심박수 측정 중…\n약 10~30초 걸려요.\n손가락을 움직이지 마세요.|Inapima mapigo ya moyo… Usisogeze kidole kwa takriban sekunde 10–30.
스트레스 측정 중…\n약 20~40초 걸려요.\n손가락을 움직이지 마세요.|Inapima kiwango cha msongo… Usisogeze kidole kwa takriban sekunde 20–40.
스트레스 측정 중…\n약 20~60초 걸릴 수 있어요.\n반지를 꽉 끼우고 손가락을 움직이지 마세요.|Inapima kiwango cha msongo… Vaa pete vizuri isiwe legevu na usisogeze kidole kwa takriban sekunde 20–60.
측정 중 문제가 발생했어요.\n잠시 후 다시 시도해 주세요.|Kipimo hakikukamilika. Jaribu tena baada ya muda mfupi.
심박수 자동 측정 간격|Muda kati ya vipimo vya kiotomatiki vya mapigo ya moyo
기본값 60분|Chaguo-msingi: dakika 60
기본 60분 (장치 확인 전)|Chaguo-msingi: dakika 60 (bado halijathibitishwa)
60분 고정 (장치 확인 전)|Dakika 60 bila kubadilika (bado haijathibitishwa)
걸음수 · 수면 · 활동|Hatua, usingizi na shughuli
제공 SDK의 해당 항목 켜기/끄기 설정 명세가 없어 변경하지 않습니다.|Pete hairuhusu kuwasha au kuzima vipimo hivi kimoja kimoja.
장치 설정 다시 읽기|Soma upya mipangilio ya pete
스마트링 연결을 확인하거나 다른 작업이 끝난 뒤 다시 시도해 주세요.|Hakikisha pete imeunganishwa, au subiri ikamilishe kazi inayoendelea.
스마트링 연결이 바뀌었습니다. 다시 시도해 주세요.|Muunganisho wa pete umebadilika. Jaribu tena.
스마트링이 요청한 설정을 적용하지 않았습니다. 장치 설정을 다시 읽어 주세요.|Pete haikutumia badiliko hilo. Soma upya mipangilio yake.
묵주기도|Rozari
반지로 기도 단수를 기록하세요.|Tumia pete yako kuhesabu mafungu ya Rozari.
묵주기도 단수기도|Sali Rozari na uhesabu mafungu
가톨릭정보|Nyenzo za Kikatoliki
가톨릭 정보|Nyenzo za Kikatoliki
매일미사·성경·성가 등 모아보기|Misa ya kila siku, Maandiko Matakatifu na nyimbo
오늘의 신비|Mafumbo ya leo
오늘의 묵상과 성경 구절|Tafakari na Maandiko Matakatifu ya leo
오늘의 묵상|Tafakari ya leo
기도 기록|Rekodi za sala
묵주기도 통계와 기록|Rekodi na takwimu za Rozari
묵주기도 통계|Takwimu za Rozari
단|mafungu
봉헌하기|Toa sala zako
WYD 봉헌하기|Toa sala kwa ajili ya WYD
취소|Ghairi
기도 기록을 먼저 마쳐 주세요.|Maliza kurekodi sala zako kwanza.
봉헌할 기도 기록이 없습니다.\n기도를 기록한 뒤 다시 시도해 주세요.|Bado hakuna sala za kutoa. Rekodi kipindi cha sala, kisha ujaribu tena.
봉헌 처리에 실패했습니다. 다시 시도해 주세요.|Hatukuweza kuwasilisha sala zako. Jaribu tena.
봉헌 처리 중 오류가 발생했습니다.|Hatukuweza kuwasilisha sala zako.
스마트링 연결 후 기록을 시작해 주세요.|Unganisha pete yako kabla ya kuanza kurekodi.
기록을 중단하시려면 클릭하세요.|Gusa ili kusimamisha kurekodi.
기록을 시작하시려면 클릭하세요.|Gusa ili kuanza kurekodi.
매일미사|Misa ya kila siku
오늘의 전례와 복음|Liturujia na Injili ya leo
가톨릭 성경|Biblia ya Kikatoliki
한국천주교회 공식 성경|Biblia rasmi ya Kanisa Katoliki nchini Korea (kwa Kikorea)
가톨릭 성가|Nyimbo za Kikatoliki
전례 성가 모음|Mkusanyiko wa nyimbo za liturujia
기도 · 묵상|Sala na tafakari
기도문|Sala
교회 기도문 모음|Mkusanyiko wa sala za Kikatoliki
거룩한 독서|Masomo ya kiroho
영성 독서 플레이리스트|Orodha ya masomo ya kiroho
미디어 · 커뮤니티|Vyombo vya habari na jumuiya
평화방송(PBC)|Kituo cha Amani (PBC)
가톨릭 공영방송|Kituo cha utangazaji cha Kikatoliki
세계 청년의 날 커뮤니티|Jumuiya ya Siku ya Vijana Duniani
매일미사·성경·성가·기도문을 한곳에서|Misa ya kila siku, Maandiko Matakatifu, nyimbo na sala, vyote sehemu moja
WYD 커뮤니티|Jumuiya ya WYD
WYD 커뮤니티 기능은 준비 중입니다.|Jumuiya ya WYD itapatikana hivi karibuni.
연결된 반지의 버전을 확인하는 중입니다.|Inakagua toleo la programu ya ndani ya pete…
반지 버전 확인 중|Inakagua programu ya ndani ya pete
반지 업데이트|Sasisho la pete
공식 업데이트 확인|Angalia kama kuna sasisho rasmi
공식 펌웨어를 확인하고 있어요.|Inatafuta programu rasmi ya pete…
설치할 새 버전이 있어요.|Kuna toleo jipya la kusakinisha.
이 반지는 최신 버전이에요.|Pete yako tayari ina toleo la karibuni.
공식 펌웨어를 내려받고 확인하고 있어요.|Inapakua na kukagua programu rasmi ya pete…
반지에 펌웨어를 전송하고 있어요.|Inatuma programu kwenye pete yako…
반지가 다시 연결되면 설치된 버전을 확인해요.|Tutakagua toleo lililosakinishwa pete itakapounganishwa tena.
새 펌웨어 버전을 확인했어요.|Tumethibitisha kuwa toleo jipya limesakinishwa kwenye pete yako.
업데이트를 확인하지 못했어요. 연결과 공식 펌웨어 정보를 확인해 주세요.|Imeshindikana kuangalia kama kuna sasisho. Kagua muunganisho na maelezo ya programu kutoka kwa mtengenezaji.
설치 결과를 확인하지 못했어요. 반지를 다시 연결한 후 버전을 확인해 주세요. 다시 설치하지 마세요.|Imeshindikana kuthibitisha usakinishaji. Unganisha pete tena kisha ukague toleo lililosakinishwa. Usisakinishe sasisho hilo tena.
다른 반지 작업이 끝나면 다시 시도해 주세요.|Jaribu tena baada ya pete kumaliza kazi inayoendelea.
이 앱에는 이 기기에 필요한 업데이트 모듈이 없어요.|Programu hii haina kipengele kinachohitajika kusasisha kifaa chako.
업데이트하려면 반지 배터리가 50% 이상이어야 해요.|Chaji ya betri ya pete lazima iwe angalau 50% kabla ya kusasisha.
설치를 시작한 후에는 취소할 수 없어요. 앱을 열어 두고 반지를 휴대폰 가까이에 두세요.|Huwezi kughairi usakinishaji baada ya kuanza. Acha programu wazi na uweke pete karibu na simu yako.
설치할 버전|Toleo la kusakinisha
설치된 버전 확인|Kagua toleo lililosakinishwa
설치 전 확인|Kabla ya kusakinisha
설치가 거부되었어요. 반지 상태와 업데이트 모듈을 확인해 주세요.|Usakinishaji umekataliwa. Kagua hali ya pete na kipengele cha kusasisha.
반지 소프트웨어|Programu ya pete
이 반지에 설치할 더 최신의 공식 업데이트가 없어요.|Hakuna sasisho rasmi jipya zaidi kwa pete hii.
설치 결과가 확인되기 전에는 반지의 다른 기능을 사용할 수 없어요. 버전 확인이 계속 실패하면 고객지원에 문의해 주세요.|Vipengele vingine vya pete havitapatikana hadi matokeo ya usakinishaji yatakapothibitishwa. Ikiwa bado huwezi kuthibitisha toleo, wasiliana na huduma kwa wateja.
제조사 서버에는 반지 모델명만 보내요. 건강 기록은 보내지 않아요.|Tunatuma jina la modeli ya pete pekee kwenye seva ya mtengenezaji. Hatutumi rekodi zako za afya.
현재 펌웨어|Toleo la sasa la programu ya ndani
하드웨어 리비전|Toleo la kifaa
업데이트 가능 여부 확인|Angalia kama kuna sasisho
업데이트 설치|Sakinisha sasisho
반지 연결 설정|Mipangilio ya muunganisho wa pete
이 환경에서는 펌웨어 업데이트를 지원하지 않습니다.|Huwezi kusasisha programu ya ndani ya pete kwa mpangilio huu.
반지를 연결한 뒤 다시 확인해 주세요.|Unganisha pete yako kisha uangalie tena.
이전 버전 확인을 마칠 때까지 기다려 주세요.|Subiri ukaguzi unaoendelea ukamilike.
반지 연결이 변경되었습니다. 다시 확인해 주세요.|Muunganisho wa pete umebadilika. Angalia tena.
반지 버전을 읽지 못했습니다. 연결을 확인한 뒤 다시 시도해 주세요.|Hatukuweza kusoma toleo la programu ya ndani. Hakikisha pete imeunganishwa, kisha ujaribu tena.
반지가 필요한 버전 정보를 제공하지 않아 설치할 수 없습니다.|Pete haikutoa taarifa za toleo zinazohitajika ili kusakinisha sasisho.
이 반지에 맞는 제조사 공식 업데이트를 확인하지 못해 설치할 수 없습니다.|Hatukuweza kuthibitisha sasisho rasmi la mtengenezaji kwa pete hii.
반지를 연결한 뒤 버전을 확인할 수 있습니다.|Unganisha pete yako ili kuangalia toleo la programu ya ndani.
연결된 반지의 버전과 업데이트 가능 여부를 확인해 주세요.|Angalia toleo la programu ya ndani ya pete yako na kama kuna sasisho.
문서를 불러오지 못했습니다.|Hatukuweza kufungua hati.
공식 문서는 한국어로 제공됩니다.|Hati rasmi inapatikana kwa Kikorea.
문의 이메일|Barua pepe ya usaidizi
이메일 보내기|Tuma barua pepe
서비스 이용·기기 연결·개인정보 등 문의 사항이 있으시면 아래 이메일로 연락해 주세요.|Tuandikie kwa barua pepe ukihitaji msaada kuhusu programu, muunganisho wa pete au faragha.
앱에 대한 상세 정보는 준비 중입니다.|Maelezo zaidi kuhusu programu yatapatikana hivi karibuni.
버그 신고 양식은 준비 중입니다.|Fomu ya kuripoti tatizo itapatikana hivi karibuni.
제목|Mada
상세 내용|Maelezo
추후 입력 가능|Bado haipatikani
제출 (준비 중)|Tuma (inakuja hivi karibuni)
내용을 준비 중입니다.\n추후 업데이트될 예정이에요.|Maudhui haya yatapatikana hivi karibuni.
수면 데이터를 불러오지 못했습니다. 다시 시도해 주세요.|Hatukuweza kupakia rekodi za usingizi. Jaribu tena.
(충분한 데이터가 모이지 않았습니다.)|(Bado hakuna rekodi za kutosha.)
시작하기|Anza
스마트링을 연결하고\n묵주기도와 건강 관리를 시작하세요|Unganisha pete yako ili uanze kusali Rozari na kufuatilia afya yako.
설정 탭에서 기기를 연결할 수 있습니다.|Unaweza kuunganisha pete yako katika Mipangilio.
앱으로 이동|Fungua programu
묵주와 건강을 함께하는 스마트링|Pete mahiri kwa Rozari na afya yako
월요일|Jumatatu
화요일|Jumanne
수요일|Jumatano
목요일|Alhamisi
금요일|Ijumaa
토요일|Jumamosi
일요일|Jumapili
월|Jtat
화|Jnne
수|Jtan
목|Alh
금|Iju
토|Jmos
일|Jpil
환희의 신비|Mafumbo ya furaha
고통의 신비|Mafumbo ya uchungu
영광의 신비|Mafumbo ya utukufu
빛의 신비|Mafumbo ya mwanga
기쁨과 감사의 묵상|Tafakari kuhusu furaha na shukrani
사랑과 헌신의 묵상|Tafakari kuhusu upendo na kujitoa
부활과 희망의 묵상|Tafakari kuhusu ufufuo na tumaini
공개와 소명의 묵상|Tafakari kuhusu utume wa Kristo na wito wetu
천사의 전언|Malaika anampasha Maria habari njema
엘리사벳 방문|Maria anamtembelea Elisabeti
예수님의 탄생|Kuzaliwa kwa Yesu
성전 봉헌|Yesu anatolewa hekaluni
성전에서 찾으신 예수님|Yesu anapatikana hekaluni
겟세마니의 기도|Yesu anasali bustanini Getsemani
채찍에 맞으심|Yesu anapigwa mijeledi
가시관 쓰심|Yesu anavikwa taji la miiba
십자가를 지심|Yesu anaubeba msalaba
십자가상에서 돌아가심|Yesu anasulubiwa na kufa msalabani
부활|Ufufuo wa Yesu
승천|Yesu anapaa mbinguni
성령 강림|Kushuka kwa Roho Mtakatifu
성모 승천|Kupalizwa kwa Bikira Maria Mbinguni
성모 대관|Bikira Maria anavikwa taji mbinguni
세례|Ubatizo wa Yesu
가나 혼잔|Harusi ya Kana
가나 혼인 잔치|Harusi ya Kana
하느님 나라 선포|Yesu anatangaza Ufalme wa Mungu
거룩한 변모|Yesu anageuka sura
마지막 만찬|Karamu ya mwisho
성모 마리아께서 하느님의 뜻을 겸손히 받아들이신 순간을 묵상합니다. 오늘도 주님의 초대에 “fiat(그렇게 하시옵소서)”로 응해 봅시다.|Tafakari jinsi Maria alivyopokea mapenzi ya Mungu kwa unyenyekevu. Leo nasi tuitikie mwaliko wa Bwana kwa moyo ulio tayari.
“내 영혼이 주님을 찬송하며, 내 마음이 내 구주 안에서 기뻐 떨치네.” 이웃을 찾아가는 사랑과 기쁨을 나누는 마음을 기릅니다.|Maria anafurahi kwa sababu ya Mungu, Mwokozi wake. Leo tushiriki furaha hiyo kwa kumtembelea au kumsaidia mtu kwa upendo.
겸손한 구유에서 태어나신 주님. 고요한 밤, 목자들에게 전해진 기쁜 소식처럼 오늘 하루에도 평화를 전하는 사람이 되어 봅시다.|Bwana anazaliwa katika hali ya unyenyekevu. Kama wachungaji waliopokea habari njema usiku ule, tuwapelekee amani watu tunaokutana nao leo.
시므온과 안나의 눈으로 주님을 바라보듯, 일상 속 작은 순간에서도 하느님의 임재를 발견해 봅시다.|Simeoni na Ana walimtambua Bwana. Nasi tuutambue uwepo wa Mungu katika mambo madogo ya kila siku.
“왜 저를 찾으셨나요?” — 아버지 일을 하는 예수님. 우리도 오늘 하루를 하느님 뜻 안에서 살아가기를 구합니다.|Yesu anajitoa kwa kazi ya Baba yake. Tuombe neema ya kuishi leo kulingana na mapenzi ya Mungu.
“내 마음은 슬픔에 죽게 되었으니, 깨어 있어 함께 기도합시다.” 고통 앞에서도 하느님과 동행하는 기도의 힘을 묵상합니다.|Akiwa na huzuni, Yesu anawaomba wanafunzi wake wakeshe na kusali pamoja naye. Tafakari jinsi sala inavyotuweka karibu na Mungu tunapoteseka.
고통을 받으시며도 사랑을 포기하지 않으신 주님. 오늘 겪는 작은 고난도 사랑 안에 봉헌해 봅시다.|Hata katika mateso, Yesu haachi kupenda. Tumtolee kwa upendo magumu madogo tunayokutana nayo leo.
조롱과 고통 속에서도 참으신 주님. 우리도 받은 상처를 치유하며, 타인을 판단하지 않는 마음을 구합니다.|Yesu anavumilia dhihaka na maumivu. Tuombe uponyaji wa majeraha yetu na tujifunze kuwapokea wengine bila kuwahukumu.
우리 죄를 대신 짊어지신 사랑. 오늘의 짐을 주님께 맡기고, 이웃의 짐을 함께 나누어 봅시다.|Kwa upendo, Yesu anabeba uzito wa dhambi zetu. Tumkabidhi mizigo yetu na tusaidie kubeba mizigo ya jirani zetu.
“다 이루어졌다.” — 완성된 사랑. 하루의 끝, 모든 것을 하느님께 맡기는 신뢰를 기릅니다.|Msalabani, Yesu anaonyesha upendo wake kikamilifu. Mwishoni mwa siku, tujifunze kumkabidhi Mungu mambo yote.
무덤이 비어 있음 — 죽음을 이기신 주님. 오늘도 절망 너머의 희망을 품고 살아갑니다.|Kaburi liko wazi na tupu: Bwana ameshinda kifo. Leo tubebe tumaini hata tunapokabiliwa na kukata tamaa.
“내가 세상 끝날까지 너희와 함께 있겠다.” 혼자가 아님을 기억하며 하루를 시작합니다.|Yesu anaahidi kubaki nasi hadi mwisho. Tuanze siku kwa kukumbuka kwamba hatuko peke yetu.
불과 같은 성령, 담대한 증거. 오늘 필요한 용기와 지혜를 성령께 구합니다.|Roho Mtakatifu anakuja kama moto na kuwapa wanafunzi ujasiri wa kutoa ushuhuda. Tumwombe atupe ujasiri na hekima tunayohitaji leo.
찬미와 감사로 하느님을 높이신 성모님. 작은 일상 속에서도 감사의 기도를 이어갑니다.|Maria anamtukuza Mungu kwa sifa na shukrani. Nasi tupate muda wa kutoa shukrani katika mambo madogo ya siku yetu.
모든 성도의 어머니 되신 성모님. 오늘 하루, 성모님의 중보 아래 우리 가족과 이웃을 봉헌합니다.|Maria ni mama wa waamini wote. Leo tuwaweke familia zetu na jirani zetu chini ya maombezi yake.
“이는 내 사랑하는 아들.” — 하느님의 사랑 안에서 우리 정체성을 묵상합니다.|Katika ubatizo wake, Yesu anatambulika kama Mwana mpendwa. Tafakari sisi ni nani tunapojitazama katika mwanga wa upendo wa Mungu.
필요한 이들의 간구에 응하신 주님. 오늘도 이웃의 필요에 관심을 기울여 봅시다.|Huko Kana, Yesu anawasikiliza watu wenye shida. Leo tuangalie mahitaji ya wale walio karibu nasi.
“회개하고 복음을 믿으라.” 하루를 새로 시작하는 회개와 소망을 품습니다.|Yesu anatualika tutubu na tuipokee Habari Njema. Tupokee mabadiliko ya moyo na tumaini linalotuwezesha kuanza upya leo.
빛 가운데 드러나신 주님의 영광. 어두운 순간에도 빛을 잃지 않도록 믿음을 구합니다.|Bwana anaonyesha utukufu wake katika mwanga. Tuombe imani ili tusipoteze mwanga huo tunapopitia nyakati ngumu.
사랑의 성찬, 우리와 함께 하시는 주님. 나눔과 섬김으로 그 사랑을 이어갑니다.|Katika Ekaristi, Bwana hubaki nasi kwa upendo. Tuuonyeshe upendo huo katika maisha yetu kwa kushiriki na kuwatumikia wengine.
평균 심박수|Wastani wa mapigo ya moyo
수면 중 심박수|Mapigo ya moyo wakati wa kulala
안정 시 심박수|Mapigo ya moyo wakati wa kupumzika
평균 걸음수|Wastani wa hatua
목표 대비|Maendeleo kuelekea lengo lako
하루 간|Wastani wa siku
변동폭|Mabadiliko ya vipimo
총 수면 시간|Jumla ya muda wa kulala
깸 횟수|Mara ulizoamka
취침 규칙성|Uthabiti wa saa za kulala
아직 데이터가 조금 더 모여야\n심박 메시지를 드릴 수 있어요.|Vipimo zaidi vinahitajika ili kuonyesha mabadiliko ya mapigo ya moyo.
산소포화도가 미세하게 떨어진 상태예요.|Vipimo vya oksijeni kwenye damu viko chini kidogo ya kawaida yako.
수면 중 상태를 한 번 점검해보는 게 좋겠어요.|Unaweza kuangalia vipimo vyako vya wakati wa kulala.
호흡과 산소 공급이 건강한 범위예요.|Vipimo vya oksijeni kwenye damu viko katika viwango vyako vya kawaida.
지금의 생활 패턴을 잘 유지해보세요.|Endelea na utaratibu wako wa kawaida.
산소포화도 변동폭이 큰 편입니다.|Vipimo vya oksijeni kwenye damu vilibadilika zaidi kuliko kawaida yako.
안정이 필요할 수 있어요.|Unaweza kuchukua muda mfupi wa kupumzika.
호흡 리듬이 안정적으로 유지되고 있습니다.|Vipimo vimebaki katika viwango vinavyofanana.
호흡 리듬이 대체로 안정적입니다.|Kwa ujumla, vipimo vimebaki katika viwango vinavyofanana.
요즘 심박수가 평소보다 살짝 높게 나왔어요.|Mapigo ya moyo yamekuwa juu kidogo kuliko kawaida yako.
몸이 조금 피곤한 건 아닌지, 오늘은 천천히 쉬어볼까요?|Ukijihisi umechoka, punguza mwendo leo.
평균 심박수가 무난하게 유지되고 있어요.|Wastani wa mapigo ya moyo haujabadilika sana.
지금 페이스 그대로 가도 좋아요.|Unaweza kuendelea na mwendo wako wa kawaida.
쉬고 있을 때 심박수가 평소보다 조금 높아요.|Mapigo ya moyo wakati wa kupumzika yamekuwa juu kidogo kuliko kawaida yako.
잠깐 숨 고르고 쉬는 시간을 가져보면 좋겠어요.|Chukua muda wa kupumua taratibu na kupumzika.
안정 시 심박수가 평소처럼 잘 유지되고 있어요.|Mapigo ya moyo wakati wa kupumzika yako karibu na kiwango chako cha kawaida.
몸이 차분한 상태예요.|Vipimo vyako havijabadilika sana.
어젯밤 수면 중 심박 패턴이 평소랑 조금 달랐어요.|Mabadiliko ya mapigo ya moyo jana usiku yalitofautiana kidogo na kawaida yako.
오늘은 무리하지 말고, 몸 신호를 잘 들어봐 주세요.|Punguza mwendo leo na uzingatie jinsi unavyojisikia.
자는 동안 심박수가 잘 내려갔어요.|Mapigo ya moyo yalipungua ulipokuwa umelala.
몸이 충분히 쉬었다는 신호예요.|Hilo linaweza kuendana na hali ya kupumzika.
평소보다 활동량이 크게 적은 날이에요. (-30% 이하)|Leo ulifanya shughuli chache kwa angalau asilimia 30 kuliko kawaida.
오늘 활동량이 평소보다 줄었어요. (-10% ~ -30%)|Leo ulifanya shughuli chache kwa asilimia 10–30 kuliko kawaida.
평소와 비슷한 활동량이에요. (±10% 이내)|Shughuli zako ziko karibu na kiwango chako cha kawaida (tofauti ya hadi asilimia 10).
평소보다 많이 움직였어요!\n활동량이 증가했습니다. (+10% 이상)|Leo ulifanya shughuli zaidi kwa angalau asilimia 10 kuliko kawaida.
달성률이 낮습니다.\n컨디션이 좋지 않았을 수 있어요. (60% 미만)|Leo umefikia chini ya asilimia 60 ya lengo lako la shughuli.
오늘 활동 목표를 달성했어요! (100% 이상)\n수고 많았어요.|Umefikia lengo la shughuli za leo. Hongera!
평소보다 수면시간이 줄었어요.|Ulilala muda mfupi kuliko kawaida.
컨디션에 영향을 줄 수 있습니다.|Huenda ukahisi tofauti leo.
총수면시간이 충분해요.|Ulilala kwa muda wa kutosha.
오늘 컨디션이 좋을 가능성이 높아요.|Huenda ukajisikia umepumzika zaidi leo.
총수면시간이 평소와 비슷해요.|Ulilala kwa muda unaokaribiana na kawaida yako.
밤에 깨는 횟수가 늘었어요.|Uliamka mara nyingi zaidi kuliko kawaida.
수면 안정성이 떨어진 신호입니다.|Huenda usingizi wako ulikatizwa zaidi kuliko kawaida.
평소보다 뒤척임이 조금 많았어요.|Usingizi wako ulikuwa na usumbufu kidogo zaidi kuliko kawaida.
밤 동안 거의 깨지 않으셨어요.|Uliamka mara chache sana usiku.
깊고 안정적인 수면이었어요.|Usingizi wako ulikuwa mzito na haukukatizwa sana.
취침 시간이 불규칙해지고 있어요.|Saa yako ya kulala imekuwa ikibadilika zaidi kuliko kawaida.
취침 패턴이 잘 유지되고 있어요.|Unaendelea kulala kwa saa zilezile.
야간 HRV|Tofauti kati ya mapigo ya moyo usiku (HRV)
메시지를 불러오고 있어요...|Inapakia muhtasari…
메시지를 불러오지 못했어요.|Hatukuweza kupakia muhtasari wako.
잠시 후 다시 확인해 주세요.|Angalia tena baada ya muda mfupi.
조금 더 모이면 알려드릴게요.|Tutaonyesha maelezo zaidi rekodi zitakapotosha.
(알 수 없음)|(Haijulikani)
홈|Mwanzo
요약|Muhtasari
건강 상태|Hali ya afya
상태|Hali
알림|Arifa
알림이 없습니다.|Hakuna arifa.
미확인 알림|Arifa ambazo hujasoma
건|vipengee
기관 연결|Muunganisho na huduma
보호자/기관 연결|Walezi na huduma za usaidizi
담당 생활지원사와 보호자 연결 정보를 표시합니다.|Tazama anwani za mhudumu wako na mlezi wako.
기기 상태|Hali ya kifaa
반지 상태|Hali ya pete
배터리, 연결 상태, 펌웨어 버전을 표시합니다.|Angalia betri, muunganisho na toleo la programu ya ndani ya pete.
컨디션 점검|Angalia jinsi unavyojisikia
재연결 중|Inaunganisha tena…
연결 확인|Angalia muunganisho
트렌드|Mabadiliko ya muda
긴급 연락|Anwani za dharura
묵주기도 화면에서 손가락을 두드리며 기도하시면, 오늘의 묵상을 마음에 새기는 시간이 됩니다.|Unaposali Rozari, gusa kwa kidole ili kuhesabu mafungu na utafakari fumbo la leo.
오늘의 심박 메시지|Muhtasari wa mapigo ya moyo leo
오늘의 건강 메세지|Muhtasari wa afya leo
평균 총 수면시간|Wastani wa jumla ya muda wa kulala
평균 깸 시간|Wastani wa muda wa kuwa macho
평균 얕은수면시간|Wastani wa muda wa usingizi mwepesi
평균 렘수면 시간|Wastani wa muda wa usingizi wa REM
평균 깊은수면시간|Wastani wa muda wa usingizi mzito
유효한 측정값을 받지 못했습니다.|Hakuna kipimo halali kilichopokelewa.
지원하지 않는 측정입니다.|Kipimo hiki hakipatikani kwenye kifaa hiki.
어젯밤 회복 데이터가 아직 없어요.\n수면 후 다시 확인보면 좋아요.|Bado hakuna rekodi ya kupata nafuu ya jana usiku. Angalia tena baada ya kulala.
지난 2주 평균과 비교할 HRV 데이터가 아직 없어요.|Vipimo vya HRV havitoshi kulinganishwa na wastani wako wa wiki mbili.
최근 2주 평균보다 회복 여력이 조금 떨어졌어요.|Kiashiria chako cha kupata nafuu kiko chini kidogo ya wastani wa wiki mbili.
잠깐 쉬어가도 괜찮아요.|Unaweza kupumzika kwa muda mfupi.
스트레스 반응이 무난하게 조절되고 있어요.|Vipimo vya msongo vimebaki katika viwango vinavyofanana.
지금 리듬 그대로 가도 좋아요.|Endelea na utaratibu wako wa kawaida.
휴식이 잘 받아들여지고 있어요.|Inaonekana muda wa kupumzika umekusaidia.
회복력이 올라가는 중이에요.|Kiashiria chako cha kupata nafuu kinaongezeka.
어젯밤 회복이 평소보다 낮았어요.|Kiashiria chako cha kupata nafuu jana usiku kilikuwa chini kuliko kawaida.
오늘은 가볍게 움직이는 게 좋아요.|Leo unaweza kuchagua shughuli zisizo nzito.
회복 지표가 며칠째 내려가고 있어요.|Kiashiria chako cha kupata nafuu kimepungua kwa siku kadhaa.
수면·휴식 패턴을 한번 점검해볼까요?|Unaweza kuangalia utaratibu wako wa kulala na kupumzika.
어제보다 회복 지표가 조금 낮아졌어요.|Kiashiria chako cha kupata nafuu kiko chini kidogo kuliko jana.
오늘은 무리하지 않는 게 좋겠어요.|Leo unaweza kupunguza mwendo.
회복 신호가 좋아 보여요.|Kiashiria chako cha kupata nafuu kimeimarika.
오늘 컨디션을 기대해도 괜찮아요.|Huenda ukajisikia umepumzika zaidi leo.
어젯밤 회복이 평소랑 비슷해요.|Kiashiria chako cha kupata nafuu jana usiku kilikuwa karibu na kawaida yako.
지금 생활 패턴을 유지해보세요.|Endelea na utaratibu wako wa kawaida.
이번 주|Wiki hii
이번 달|Mwezi huu
최근 3개월|Miezi mitatu iliyopita
평소보다 낮은 편이라 몸이 편안했을 수 있어요.|Kipimo kilikuwa chini kuliko kawaida. Hilo linaweza kuendana na hali ya kupumzika.
무난하게 유지되고 있어요.|Vipimo havijabadilika sana.
조금 활발한 편이에요. 충분히 쉬어주세요.|Kipimo kilikuwa juu kidogo. Tenga muda wa kupumzika.
평소보다 높은 편이라 오늘은 천천히 쉬어볼까요?|Kipimo kilikuwa juu kuliko kawaida. Leo unaweza kupunguza mwendo.
휴식이 잘 된 순간이에요.|Hilo linaweza kuendana na kipindi cha kupumzika.
몸이 차분해진 구간이 있었어요.|Kulikuwa na kipindi ambacho vipimo vilikuwa chini.
활동이나 긴장이 있었을 수 있어요.|Shughuli au msongo huenda uliathiri kipimo hicho.
가벼운 운동이나 스트레스 때 흔히 나오는 수준이에요.|Hali hii inaweza kutokea unapofanya mazoezi mepesi au ukiwa na msongo.
크게 벗어나지 않은 범위예요.|Kipimo hicho kilikuwa karibu na kiwango chako cha kawaida.
조금만 더 움직여볼까요?|Ukiongeza shughuli kidogo, unaweza kulikaribia lengo lako.
아주 활발하게 움직인 하루였어요.|Leo ulikuwa na shughuli nyingi.
미사 · 말씀|Misa Takatifu na Maandiko Matakatifu
확인|Thibitisha
동의|Ninakubali
수락|Kubali
이전 날|Siku iliyotangulia
다음 날|Siku inayofuata
''';

const swPatterns = r'''
{1}: average {2} bpm|{1}: wastani wa {2} bpm
{1}: lowest {2} bpm|{1}: kiwango cha chini {2} bpm
{1}: highest {2} bpm|{1}: kiwango cha juu {2} bpm
{1}: no heart rate data yet.|{1}: Hakuna vipimo vya mapigo ya moyo bado.
You reached about {1}% of your goal today.|Umefikia takribani asilimia {1} ya lengo lako leo.
You reached about {1}% of your goal today!|Umefikia takribani asilimia {1} ya lengo lako leo!
Couldn’t open email. Write to {1} directly.|Imeshindikana kufungua programu ya barua pepe. Andika moja kwa moja kwa {1}.
{1}:00|{1}:00
Goal: {1} steps|Lengo: hatua {1}
Couldn’t disconnect the ring.|Imeshindikana kutenganisha pete.
Couldn’t load the data.|Imeshindikana kupakia data.
Automatic interval: {1} min|Kipimo kiotomatiki kila dakika {1}
{1} min|Dakika {1}
{1} min ago|Dakika {1} zilizopita
{1} h ago|Saa {1} zilizopita
{1} h {2} min ago|Saa {1} na dakika {2} zilizopita
Yesterday|Jana
{1} days ago|Siku {1} zilizopita
{1} h {2} min|Saa {1} na dakika {2}
Average: {1} h {2} min|Wastani: saa {1} na dakika {2}
Bedtime {1} · Wake-up {2}|Kulala {1} · Kuamka {2}
Charging · {1}|Inachaji · {1}
Reconnecting to {1}…|Inaunganisha tena na {1}…
Connected to {1}|Imeunganishwa na {1}
{1}\nPlease wait a moment.|{1}\nSubiri kidogo.
Heart rate: {1}|Mapigo ya moyo: {1}
Blood oxygen: {1}|Oksijeni kwenye damu: {1}
Ring-estimated stress score: {1} pts|Alama ya msongo iliyokadiriwa na pete: {1}
Version {1} ({2})|Toleo {1} ({2})
1 decade|Fungu 1 la Rozari
{1} decades|Mafungu {1} ya Rozari
Offer your {1} for World Youth Day Seoul 2027?|Je, ungependa kutolea {1} kwa Siku ya Vijana Duniani, Seoul 2027?
Your offering of {1} was sent. Thank you.|Sadaka yako ya {1} imetumwa. Asante.
Five reflections: {1}|Tafakari tano: {1}
Focus on reflection {1} today.|Leo zingatia tafakari ya {1}.
''';
