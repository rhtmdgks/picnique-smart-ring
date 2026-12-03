const filMessages = r'''
목표 편집|I-edit ang mga target
일일 활동 목표|Mga target sa aktibidad bawat araw
저장|I-save
정수를 입력해 주세요 ({min}~{max}).|Maglagay ng buong bilang mula {min} hanggang {max}.
{min}~{max} km를 소수 둘째 자리까지 입력해 주세요.|Maglagay ng {min} hanggang {max} km, na may hanggang dalawang digit pagkatapos ng tuldok.
목표를 저장하지 못했어요.|Hindi na-save ang mga target mo.
측정 데이터|Mga naitalang sukat
다음 {slot}에는 이전과 비슷한 조건에서 재보세요.|Sa susunod na pagsukat sa {slot}, subukang gumamit ng kaparehong kondisyon.
다음 {slot} 측정에 당시 하던 일을 같이 기록해 보세요.|Sa susunod na pagsukat sa {slot}, itala rin kung ano ang ginagawa mo noon.
3일 연속 {slot} 산소포화도가 이전보다 높았어요.|Tatlong araw na mas mataas kaysa dati ang sukat ng oxygen sa dugo sa {slot}.
3일 연속 {slot} 산소포화도가 이전보다 낮았어요.|Tatlong araw na mas mababa kaysa dati ang sukat ng oxygen sa dugo sa {slot}.
최근 3일 평균 {value} · 차이 {diff} · {n}회|Karaniwan sa 3 araw: {value} · Pagkakaiba: {diff} · {n} pagsukat
수면 인사이트|Obserbasyon sa tulog
활동 인사이트|Obserbasyon sa aktibidad
{h}시간 {m}분|{h} oras {m} minuto
{n}걸음|{n} hakbang
이전 기록보다 {value} 적었어요.|Mas mababa ito nang {value} kumpara sa dati mong mga tala.
이전 기록보다 {value} 많았어요.|Mas mataas ito nang {value} kumpara sa dati mong mga tala.
비교할 야간 수면 기록이 없어요.|Walang tala ng tulog sa gabi para maihambing.
비교할 하루 걸음 기록이 없어요.|Walang tala ng kabuuang hakbang sa araw para maihambing.
이 날짜에 기록된 {value}|Naitala noong petsang ito: {value}
비교에 사용할 앞선 기록이 더 필요해요.|Kailangan pa ng mas maraming naunang tala para makapaghambing.
최근 14일 중 비교 가능 {n}일 · 최소 5일 필요|{n} araw na maihahambing sa nakalipas na 14 na araw · Kailangan ng 5 man lang
선택 기록 {value} · 이전 {n}일 중앙값 {baseline}|Napiling tala: {value} · Median sa {n} naunang araw: {baseline}
다음 취침 계획을 잡을 때 평소 수면 시간과 다음 기상 시각을 함께 참고해 보세요.|Sa pagpili ng oras ng pagtulog, isaalang-alang ang karaniwan mong tagal ng tulog at ang susunod mong oras ng paggising.
잠든 시각과 일어난 시각을 함께 보면 어느 쪽이 달라졌는지 확인할 수 있어요.|Paghambingin ang oras ng pagkakatulog at paggising para makita kung alin ang nagbago.
비슷한 일정의 하루를 골라 날짜별 걸음수를 비교해 보세요.|Pumili ng araw na katulad ang iskedyul at paghambingin ang kabuuang hakbang.
언어|Wika
시스템 설정 따르기|Sundin ang setting ng telepono
휴대폰의 앱 언어 또는 시스템 언어를 사용합니다.|Gagamitin ang wikang itinakda para sa app o sa telepono.
언어 설정을 저장하지 못했습니다.|Hindi na-save ang setting ng wika.
가톨릭|Buhay Katoliko
헬스케어|Kalusugan
설정|Mga setting
시스템 설정|Mga setting ng system
개인정보 처리방침|Patakaran sa privacy
서비스 이용약관|Mga tuntunin ng serbisyo
문의하기|Makipag-ugnayan sa amin
앱 정보|Tungkol sa app
버그 신고|Mag-ulat ng problema
건강 모니터링 설정|Pagsubaybay sa kalusugan
배터리·충전 알림|Mga abiso sa baterya at pag-charge
Apple 건강|Apple Health
펌웨어 업데이트|Pag-update ng firmware
측정 범위|Saklaw ng mga sukat
일별 측정 범위|Saklaw ng mga sukat kada araw
주별 측정 범위|Saklaw ng mga sukat kada linggo
이전 측정|Nakaraang sukat
다음 측정|Susunod na sukat
기록된 밤 평균|Karaniwan kada gabing naitala
이전 수면 구간|Naunang yugto ng tulog
다음 수면 구간|Susunod na yugto ng tulog
{time}에 일어났어요|Nagising ka nang {time}.
MAC 주소|MAC address
수면 단계|Mga yugto ng pagtulog
최근 측정|Pinakabagong sukat
심박 인사이트|Obserbasyon sa tibok ng puso
혈중산소 인사이트|Obserbasyon sa oxygen sa dugo
점|puntos
%p|puntos na porsiyento
링 추정 점수|Tinatayang marka mula sa singsing
링 추정 스트레스 점수|Tinatayang marka ng stress mula sa singsing
{slot} 평균이 내 이전 기록보다 {diff} 높았어요.|Ang karaniwang sukat sa {slot} ay mas mataas nang {diff} kaysa sa dati mong tala sa oras na iyon.
{slot} 평균이 내 이전 기록보다 {diff} 낮았어요.|Ang karaniwang sukat sa {slot} ay mas mababa nang {diff} kaysa sa dati mong tala sa oras na iyon.
선택일 평균 {value} · 측정 {n}회|Napiling araw: karaniwang {value} · {n} pagsukat
같은 시간대 {days}일의 중앙값 {value} · 측정 {n}회|Median ng mga karaniwan sa {days} naunang araw: {value} · {n} pagsukat
기록한 {days}일 모두 {late} 평균이 더 높았어요.|Mas mataas ang karaniwang sukat sa {late} sa lahat ng {days} araw na may magkaparis na tala.
기록한 {days}일 모두 {late} 평균이 더 낮았어요.|Mas mababa ang karaniwang sukat sa {late} sa lahat ng {days} araw na may magkaparis na tala.
{days}일 중 {n}일, {late} 평균이 더 높았어요.|Mas mataas ang karaniwang sukat sa {late} sa {n} sa {days} araw na may magkaparis na tala.
{days}일 중 {n}일, {late} 평균이 더 낮았어요.|Mas mababa ang karaniwang sukat sa {late} sa {n} sa {days} araw na may magkaparis na tala.
날짜별 차이의 중앙값 {diff} · 측정 {n}회|Median ng pagkakaiba sa mga araw na may magkaparis na tala: {diff} · {n} pagsukat
비교 기록 {dates}|Mga sukat na pinaghambing: {dates}
앱 자동 측정|Mga awtomatikong sukat ng app
직접 측정|Mga manwal na sukat
오전|Umaga
오후|Hapon
측정 {n}회|Mga pagsukat: {n}
이 기간의 측정 {n}회로 계산했어요.|Kinalkula mula sa {n} pagsukat sa panahong ito.
처음 관측된 시각|Unang oras na naitala
처음 관측된 기간|Unang panahong may tala
측정 요약|Buod ng mga sukat
건강 지표|Mga sukatan ng kalusugan
일상 기록|Mga tala araw-araw
기기 관리|Mga setting ng device
앱 관리|Mga setting ng app
건강 요약|Buod ng kalusugan
날짜 선택|Pumili ng petsa
이전 달|Nakaraang buwan
다음 달|Susunod na buwan
닫기|Isara
스마트링이 연결된 뒤 다시 새로고침해 주세요.|Ikonekta ang singsing, saka i-refresh ulit.
다른 스마트링 작업이 끝난 뒤 다시 새로고침해 주세요.|Hintaying matapos ang kasalukuyang gawain ng singsing, saka i-refresh ulit.
스마트링 기록을 가져오지 못했습니다.|Hindi nakuha ang pinakabagong tala sa singsing.
차트|Tsart
뒤로|Bumalik
저장된 기록을 불러오지 못했어요.|Hindi nabuksan ang mga naka-save na tala.
기록된 현지 시각|Lokal na oras ng pagtatala
이 날짜에 기록된 활동이 없어요.|Walang naitalang aktibidad sa petsang ito.
이 날짜의 시간대별 활동 기록이 없어요.|Walang tala ng aktibidad ayon sa oras sa petsang ito.
불러오는 중|Nilo-load
새로고침|I-refresh
기도 기록을 저장하지 못했습니다.|Hindi na-save ang tala ng pagdarasal.
기록 시작|Simulan ang pagtatala
기록 마치기|Tapusin ang pagtatala
1단 추가|Magdagdag ng isang dekada
스마트링 연결|Ikonekta ang smart ring
스마트링|Smart ring
연결하기|Ikonekta
연결 끊기|Idiskonekta
스마트링 연결을 끊었습니다.|Nadiskonekta na ang singsing.
스마트링 검색 중|Naghahanap ng smart ring
스마트링 연결 중|Kumokonekta sa iyong singsing
연결 준비 중|Inihahanda ang koneksyon
이전 연결 정리가 끝나면 자동으로 연결해요.|Awtomatikong kokonekta kapag natapos nang isara ang dating koneksyon.
이전 연결을 정리하지 못했어요. 잠시 후 다시 시도해 주세요.|Hindi maisara ang dating koneksyon. Subukan ulit maya-maya.
스마트링을 찾았어요|May nahanap na singsing
탐색을 마쳤어요|Tapos na ang paghahanap
주변 기기 탐색|Mga kalapit na device
스마트링 검색 오류|Hindi matagumpay ang paghahanap ng singsing
스마트링 검색이 끝났는지 확인하지 못했어요. 다시 탐색해 주세요.|Hindi matiyak kung tapos na ang paghahanap. Maghanap ulit.
주변 기기 UUID|UUID ng peripheral
기기 ID|ID ng device
연결할 스마트링을 선택해 주세요|Piliin ang smart ring na ikokonekta
탐색 중|Naghahanap
다시 탐색|Maghanap ulit
주변 스마트링을 찾고 있어요|Naghahanap ng mga kalapit na singsing…
아직 발견된 스마트링이 없어요|Wala pang nahanap na singsing.
최근 연결한 기기|Kamakailang ikinonekta
최근 연결된 기기|Kamakailang ikinonekta
연결됨|Konektado
연결된 스마트링|Konektadong smart ring
연결된 스마트링 없음|Walang nakakonektang singsing
자동 재연결 대기|Naghihintay na muling kumonekta
(이름 없음)|(Device na walang pangalan)
유효한 기기 주소가 없습니다.|Walang wastong address ang device na ito.
스마트링과 연결하고 있어요|Kumokonekta sa iyong singsing…
반지가 가까이 있는지 확인한 뒤\n잠시만 기다려 주세요|Ilapit ang singsing at maghintay sandali.
연결이 끝나면 건강 데이터를\n바로 확인할 수 있어요|Makikita mo ang datos sa kalusugan kapag nakakonekta na ang singsing.
로그아웃|Mag-sign out
알림 권한이 필요합니다. 설정에서 알림을 허용해 주세요.|Payagan ang mga abiso sa mga setting ng telepono.
블루투스를 켠 뒤 다시 검색해 주세요.|I-on ang Bluetooth at maghanap ulit.
설정에서 이 앱의 블루투스 권한을 허용해 주세요.|Payagan ang app na gumamit ng Bluetooth sa Mga setting.
이 기기는 블루투스 스마트링 연결을 지원하지 않습니다.|Hindi sinusuportahan ng device na ito ang pagkonekta ng smart ring sa Bluetooth.
블루투스가 준비되지 않았습니다. 다시 검색해 주세요.|Hindi pa handa ang Bluetooth. Maghanap ulit.
스마트링 검색을 시작하지 못했어요. 블루투스 상태를 확인해 주세요.|Hindi nasimulan ang paghahanap. Suriin ang Bluetooth at subukan ulit.
설정에서 앱의 주변 기기 권한을 허용해 주세요.|Payagan ang access sa mga kalapit na device sa Mga setting.
스마트링 검색을 위해 위치 권한을 허용해 주세요.|Payagang gamitin ang lokasyon para makahanap ng mga singsing.
블루투스·근처 기기 권한을 허용한 뒤 다시 시도해 주세요.|Payagan ang Bluetooth at access sa mga kalapit na device, saka subukan ulit.
위치 서비스를 켜고 권한을 허용한 뒤 다시 시도해 주세요.|I-on ang mga serbisyo ng lokasyon, payagan ang access, at subukan ulit.
블루투스 탐색을 시작하지 못했어요. 권한 설정을 확인해 주세요.|Hindi nakapaghanap ng mga device. Suriin ang mga pahintulot sa Bluetooth.
연결에 실패했습니다. 다시 시도해 주세요.|Hindi nakakonekta. Subukan ulit.
연결에 실패했습니다. 다시 검색해 주세요.|Hindi nakakonekta. Maghanap ulit.
최신 데이터를 동기화하고 있습니다…|Sini-sync ang pinakabagong datos…
기기가 연결되지 않았습니다.\n연결 후 현재 데이터로 갱신됩니다.|Walang nakakonektang singsing. Ikonekta ito para makita ang pinakabagong datos.
심박수|Tibok ng puso
혈중 산소 포화도|Saturation ng oxygen sa dugo
혈중산소포화도|Saturation ng oxygen sa dugo
혈중산소|Oxygen sa dugo
산소포화도|Oxygen sa dugo
스트레스|Stress
수면|Tulog
활동|Aktibidad
걸음수|Bilang ng hakbang
걸음|hakbang
거리|Distansya
칼로리|Calories
배터리|Baterya
충전 중|Nagcha-charge
배터리 조회 중…|Tinitingnan ang baterya…
배터리 —|Baterya —
데이터 없음|Walang datos
측정 데이터 없음|Wala pang pagsukat
수면 데이터 없음|Walang datos ng tulog
지난 밤 수면 없음|Walang naitalang tulog kagabi
불러오기 오류|Hindi na-load ang datos
대기 중|Naghihintay…
방금 전|Ngayon lang
오늘|Ngayong araw
평균|Karaniwan
최소|Pinakamababa
최대|Pinakamataas
수면 점수|Marka ng tulog
점수|puntos
얕은 수면|Mababaw na tulog
렘 수면|Tulog na REM
깊은 수면|Malalim na tulog
깸|Gising
깨어|Gising
깊은|Malalim
얕은|Mababaw
안정|Karaniwan
주의|Mag-ingat
경고|Babala
위험|Mataas na panganib
심각|Malubha
80% 미만 주의|Mas mababa sa 80% · mag-ingat
80% 미만 · 주의|Mas mababa sa 80% · mag-ingat
90% 이상|90% pataas
1일|1 araw
1주|1 linggo
1개월|1 buwan
3개월|3 buwan
측정하기|Sukatin
실시간 데이터|Live na datos
측정이 끝날 때까지 손가락을 가만히 두세요.|Huwag igalaw ang daliri hanggang matapos ang pagsukat.
측정 중 받은 값|Natanggap na sukat
동기화 대기 중|Hinihintay ang pag-sync
동기화가 끝나면 자동으로 측정해요.|Kusang magsisimula ang pagsukat kapag tapos na ang pag-sync.
동기화가 아직 진행 중이에요. 완료 후 다시 측정해 주세요.|Patuloy pa ang pag-sync. Magsukat muli kapag tapos na ito.
측정 준비 중|Inihahanda ang pagsukat
블루투스 연결됨 · 측정 준비 중|Nakakonekta ang Bluetooth · Inihahanda ang pagsukat
링이 준비되면 측정을 시작해요.|Magsisimula ang pagsukat kapag handa na ang singsing.
측정 중…|Nagsusukat…
측정 완료|Tapos na ang pagsukat
스마트링이 연결되어 있지 않아요.\n설정에서 반지 연결을 확인해 주세요.|Hindi nakakonekta ang singsing. Suriin ang koneksyon sa Mga setting.
반지 연결·준비가 완료된 후 측정해 주세요.\n잠시 후 다시 시도해 주세요.|Hintaying makakonekta at maging handa ang singsing, saka subukan ulit.
산소포화도 측정 중…\n약 20~40초 걸려요.\n손가락을 움직이지 마세요.|Sinusukat ang oxygen sa dugo… Huwag igalaw ang daliri nang mga 20–40 segundo.
심박수 측정 중…\n약 10~30초 걸려요.\n손가락을 움직이지 마세요.|Sinusukat ang tibok ng puso… Huwag igalaw ang daliri nang mga 10–30 segundo.
스트레스 측정 중…\n약 20~40초 걸려요.\n손가락을 움직이지 마세요.|Sinusukat ang stress… Huwag igalaw ang daliri nang mga 20–40 segundo.
스트레스 측정 중…\n약 20~60초 걸릴 수 있어요.\n반지를 꽉 끼우고 손가락을 움직이지 마세요.|Sinusukat ang stress… Isuot nang lapat ang singsing at huwag igalaw ang daliri nang mga 20–60 segundo.
측정 중 문제가 발생했어요.\n잠시 후 다시 시도해 주세요.|Hindi natapos ang pagsukat. Subukan ulit mamaya.
심박수 자동 측정 간격|Agwat ng awtomatikong pagsukat ng tibok ng puso
기본값 60분|Default: 60 minuto
기본 60분 (장치 확인 전)|Default: 60 minuto (hindi pa nakukumpirma)
60분 고정 (장치 확인 전)|Nakatakda sa 60 minuto (hindi pa nakukumpirma)
걸음수 · 수면 · 활동|Mga hakbang, tulog at aktibidad
제공 SDK의 해당 항목 켜기/끄기 설정 명세가 없어 변경하지 않습니다.|Hindi nag-aalok ang singsing ng setting para i-on o i-off ang mga ito.
장치 설정 다시 읽기|Basahing muli ang mga setting ng singsing
스마트링 연결을 확인하거나 다른 작업이 끝난 뒤 다시 시도해 주세요.|Tiyaking nakakonekta ang singsing o hintaying matapos ang kasalukuyang gawain.
스마트링 연결이 바뀌었습니다. 다시 시도해 주세요.|Nagbago ang koneksyon ng singsing. Subukan ulit.
스마트링이 요청한 설정을 적용하지 않았습니다. 장치 설정을 다시 읽어 주세요.|Hindi nailapat ng singsing ang pagbabago. Basahing muli ang mga setting nito.
묵주기도|Rosaryo
반지로 기도 단수를 기록하세요.|Bilangin ang mga dekada ng Rosaryo gamit ang singsing.
묵주기도 단수기도|Magdasal ng Rosaryo at bilangin ang mga dekada
가톨릭정보|Mga babasahing Katoliko
가톨릭 정보|Mga babasahing Katoliko
매일미사·성경·성가 등 모아보기|Pang-araw-araw na Misa, Banal na Kasulatan at mga awit
오늘의 신비|Mga misteryo ngayong araw
오늘의 묵상과 성경 구절|Pagninilay at Banal na Kasulatan ngayong araw
오늘의 묵상|Pagninilay ngayong araw
기도 기록|Mga tala ng pagdarasal
묵주기도 통계와 기록|Mga tala at estadistika ng Rosaryo
묵주기도 통계|Estadistika ng Rosaryo
단|dekada ng Rosaryo
봉헌하기|Mag-alay ng dasal
WYD 봉헌하기|Mag-alay ng dasal para sa WYD
취소|Kanselahin
기도 기록을 먼저 마쳐 주세요.|Tapusin muna ang pagtatala ng iyong dasal.
봉헌할 기도 기록이 없습니다.\n기도를 기록한 뒤 다시 시도해 주세요.|Wala pang dasal na maiaalay. Magtala muna ng dasal at subukan ulit.
봉헌 처리에 실패했습니다. 다시 시도해 주세요.|Hindi naipadala ang iyong alay na dasal. Subukan ulit.
봉헌 처리 중 오류가 발생했습니다.|Hindi naipadala ang iyong alay na dasal.
스마트링 연결 후 기록을 시작해 주세요.|Ikonekta ang singsing bago magsimulang magtala.
기록을 중단하시려면 클릭하세요.|I-tap para ihinto ang pagtatala.
기록을 시작하시려면 클릭하세요.|I-tap para simulan ang pagtatala.
매일미사|Pang-araw-araw na Misa
오늘의 전례와 복음|Liturhiya at Ebanghelyo ngayong araw
가톨릭 성경|Bibliyang Katoliko
한국천주교회 공식 성경|Opisyal na Bibliya ng Simbahang Katoliko sa Korea (Koreano)
가톨릭 성가|Mga awiting Katoliko
전례 성가 모음|Koleksiyon ng mga awiting panliturhiya
기도 · 묵상|Panalangin at pagninilay
기도문|Mga panalangin
교회 기도문 모음|Koleksiyon ng mga panalanging Katoliko
거룩한 독서|Espirituwal na pagbabasa
영성 독서 플레이리스트|Playlist para sa espirituwal na pagbabasa
미디어 · 커뮤니티|Media at komunidad
평화방송(PBC)|Peace Broadcasting (PBC)
가톨릭 공영방송|Himpilang Katoliko
세계 청년의 날 커뮤니티|Komunidad ng World Youth Day
매일미사·성경·성가·기도문을 한곳에서|Pang-araw-araw na Misa, Kasulatan, mga awit at panalangin sa iisang lugar
WYD 커뮤니티|Komunidad ng WYD
WYD 커뮤니티 기능은 준비 중입니다.|Parating na ang komunidad ng WYD.
연결된 반지의 버전을 확인하는 중입니다.|Tinitingnan ang firmware ng nakakonektang singsing…
반지 버전 확인 중|Tinitingnan ang firmware ng singsing
반지 업데이트|Update ng singsing
공식 업데이트 확인|Tingnan kung may opisyal na update
공식 펌웨어를 확인하고 있어요.|Hinahanap ang opisyal na firmware…
설치할 새 버전이 있어요.|May bagong bersyong puwedeng i-install.
이 반지는 최신 버전이에요.|Nasa pinakabagong bersyon na ang singsing mo.
공식 펌웨어를 내려받고 확인하고 있어요.|Dina-download at sinusuri ang opisyal na firmware…
반지에 펌웨어를 전송하고 있어요.|Ipinapadala ang firmware sa singsing mo…
반지가 다시 연결되면 설치된 버전을 확인해요.|Susuriin ang naka-install na bersyon kapag nakakonekta na ulit ang singsing mo.
새 펌웨어 버전을 확인했어요.|Nakumpirmang naka-install na ang bagong firmware sa singsing mo.
업데이트를 확인하지 못했어요. 연결과 공식 펌웨어 정보를 확인해 주세요.|Hindi matiyak kung may update. Tingnan ang koneksyon at ang impormasyon ng gumawa tungkol sa firmware.
설치 결과를 확인하지 못했어요. 반지를 다시 연결한 후 버전을 확인해 주세요. 다시 설치하지 마세요.|Hindi makumpirma ang pag-install. Ikonekta muli ang singsing at tingnan ang naka-install na bersyon. Huwag i-install muli ang update.
다른 반지 작업이 끝나면 다시 시도해 주세요.|Subukan ulit kapag tapos na ang kasalukuyang gawain ng singsing.
이 앱에는 이 기기에 필요한 업데이트 모듈이 없어요.|Wala sa app na ito ang update module na kailangan ng device mo.
업데이트하려면 반지 배터리가 50% 이상이어야 해요.|I-charge muna ang singsing hanggang sa hindi bababa sa 50% bago mag-update.
설치를 시작한 후에는 취소할 수 없어요. 앱을 열어 두고 반지를 휴대폰 가까이에 두세요.|Hindi na makakansela ang pag-install kapag nagsimula na ito. Panatilihing bukas ang app at ilapit ang singsing sa telepono.
설치할 버전|Bersyong i-install
설치된 버전 확인|Tingnan ang naka-install na bersyon
설치 전 확인|Bago mag-install
설치가 거부되었어요. 반지 상태와 업데이트 모듈을 확인해 주세요.|Hindi tinanggap ang pag-install. Tingnan ang katayuan ng singsing at ang update module.
반지 소프트웨어|Software ng singsing
이 반지에 설치할 더 최신의 공식 업데이트가 없어요.|Walang mas bagong opisyal na update na available para sa singsing na ito.
설치 결과가 확인되기 전에는 반지의 다른 기능을 사용할 수 없어요. 버전 확인이 계속 실패하면 고객지원에 문의해 주세요.|Hindi muna magagamit ang iba pang feature ng singsing hangga’t hindi nakukumpirma ang resulta ng pag-install. Kung hindi pa rin makumpirma ang bersyon, makipag-ugnayan sa customer support.
제조사 서버에는 반지 모델명만 보내요. 건강 기록은 보내지 않아요.|Pangalan lang ng modelo ng singsing ang ipinapadala namin sa server ng gumawa. Hindi namin ipinapadala ang mga tala mo sa kalusugan.
현재 펌웨어|Kasalukuyang firmware
하드웨어 리비전|Bersiyon ng hardware
업데이트 가능 여부 확인|Tingnan kung may update
업데이트 설치|I-install ang update
반지 연결 설정|Mga setting ng koneksyon ng singsing
이 환경에서는 펌웨어 업데이트를 지원하지 않습니다.|Hindi sinusuportahan ang pag-update ng firmware sa setup na ito.
반지를 연결한 뒤 다시 확인해 주세요.|Ikonekta ang singsing at tingnan muli.
이전 버전 확인을 마칠 때까지 기다려 주세요.|Hintaying matapos ang kasalukuyang pagsusuri.
반지 연결이 변경되었습니다. 다시 확인해 주세요.|Nagbago ang koneksyon ng singsing. Tingnan muli.
반지 버전을 읽지 못했습니다. 연결을 확인한 뒤 다시 시도해 주세요.|Hindi nabasa ang bersiyon ng firmware. Suriin ang koneksyon at subukan ulit.
반지가 필요한 버전 정보를 제공하지 않아 설치할 수 없습니다.|Hindi ibinigay ng singsing ang detalye ng bersiyon na kailangan para makapag-install ng update.
이 반지에 맞는 제조사 공식 업데이트를 확인하지 못해 설치할 수 없습니다.|Walang mapatunayang opisyal na update para sa singsing na ito.
반지를 연결한 뒤 버전을 확인할 수 있습니다.|Ikonekta ang singsing para makita ang bersiyon ng firmware.
연결된 반지의 버전과 업데이트 가능 여부를 확인해 주세요.|Tingnan ang bersiyon ng firmware ng singsing at kung may available na update.
문서를 불러오지 못했습니다.|Hindi nabuksan ang dokumento.
공식 문서는 한국어로 제공됩니다.|Nasa wikang Koreano ang opisyal na dokumento.
문의 이메일|Email ng suporta
이메일 보내기|Magpadala ng email
서비스 이용·기기 연결·개인정보 등 문의 사항이 있으시면 아래 이메일로 연락해 주세요.|I-email kami kung kailangan mo ng tulong sa app, koneksyon ng singsing, o privacy.
앱에 대한 상세 정보는 준비 중입니다.|Madaragdagan ang impormasyon tungkol sa app sa susunod.
버그 신고 양식은 준비 중입니다.|Magiging available sa lalong madaling panahon ang form ng pag-uulat ng problema.
제목|Paksa
상세 내용|Mga detalye
추후 입력 가능|Hindi pa available
제출 (준비 중)|Isumite (hindi pa available)
내용을 준비 중입니다.\n추후 업데이트될 예정이에요.|May idadagdag na nilalaman sa susunod.
수면 데이터를 불러오지 못했습니다. 다시 시도해 주세요.|Hindi na-load ang datos ng tulog. Subukan ulit.
(충분한 데이터가 모이지 않았습니다.)|(Hindi pa sapat ang datos.)
시작하기|Magsimula
스마트링을 연결하고\n묵주기도와 건강 관리를 시작하세요|Ikonekta ang singsing para masubaybayan ang kalusugan mo at makapagdasal ng Rosaryo.
설정 탭에서 기기를 연결할 수 있습니다.|Maaari mong ikonekta ang singsing sa Mga setting.
앱으로 이동|Buksan ang app
묵주와 건강을 함께하는 스마트링|Smart ring para sa Rosaryo at sa iyong kalusugan.
월요일|Lunes
화요일|Martes
수요일|Miyerkules
목요일|Huwebes
금요일|Biyernes
토요일|Sabado
일요일|Linggo
월|Lun
화|Mar
수|Miy
목|Huw
금|Biy
토|Sab
일|Ling
환희의 신비|Mga Misteryo ng Tuwa
고통의 신비|Mga Misteryo ng Hapis
영광의 신비|Mga Misteryo ng Luwalhati
빛의 신비|Mga Misteryo ng Liwanag
기쁨과 감사의 묵상|Pagninilay sa kagalakan at pasasalamat
사랑과 헌신의 묵상|Pagninilay sa pag-ibig at pagtatalaga
부활과 희망의 묵상|Pagninilay sa muling pagkabuhay at pag-asa
공개와 소명의 묵상|Pagninilay sa paglilingkod ni Kristo at sa ating tawag
천사의 전언|Ang Pagbati ng Anghel kay Maria
엘리사벳 방문|Ang Pagdalaw ni Maria kay Elisabet
예수님의 탄생|Ang Pagsilang ni Hesus
성전 봉헌|Ang Paghahandog kay Hesus sa Templo
성전에서 찾으신 예수님|Ang Pagkatagpo kay Hesus sa Templo
겟세마니의 기도|Ang Pananalangin ni Hesus sa Halamanan ng Getsemani
채찍에 맞으심|Ang Paghampas kay Hesus
가시관 쓰심|Ang Pagpuputong ng Koronang Tinik kay Hesus
십자가를 지심|Ang Pagpasan ni Hesus ng Krus
십자가상에서 돌아가심|Ang Pagpapako at Pagkamatay ni Hesus sa Krus
부활|Ang Muling Pagkabuhay ni Hesus
승천|Ang Pag-akyat ni Hesus sa Langit
성령 강림|Ang Pagbaba ng Espiritu Santo
성모 승천|Ang Pag-aakyat kay Maria sa Langit
성모 대관|Ang Pagpuputong ng Korona kay Maria
세례|Ang Pagbibinyag kay Hesus
가나 혼잔|Ang Kasalan sa Cana
가나 혼인 잔치|Ang Kasalan sa Cana
하느님 나라 선포|Ang Pagpapahayag ng Kaharian ng Diyos
거룩한 변모|Ang Pagbabagong-Anyo ni Hesus
마지막 만찬|Ang Huling Hapunan
성모 마리아께서 하느님의 뜻을 겸손히 받아들이신 순간을 묵상합니다. 오늘도 주님의 초대에 “fiat(그렇게 하시옵소서)”로 응해 봅시다.|Pagnilayan ang mapagpakumbabang pagtanggap ni Maria sa kalooban ng Diyos. Paano rin tayo makatutugon sa paanyaya ng Panginoon ngayong araw?
“내 영혼이 주님을 찬송하며, 내 마음이 내 구주 안에서 기뻐 떨치네.” 이웃을 찾아가는 사랑과 기쁨을 나누는 마음을 기릅니다.|Nagagalak si Maria sa Diyos na nagliligtas. Ngayong araw, maibabahagi natin ang galak na iyon sa paglapit sa kapwa nang may malasakit.
겸손한 구유에서 태어나신 주님. 고요한 밤, 목자들에게 전해진 기쁜 소식처럼 오늘 하루에도 평화를 전하는 사람이 되어 봅시다.|Isinilang ang Panginoon sa payak na sabsaban. Gaya ng mga pastol na tumanggap ng mabuting balita, dalhin natin ang kapayapaan sa mga makakasalamuha natin.
시므온과 안나의 눈으로 주님을 바라보듯, 일상 속 작은 순간에서도 하느님의 임재를 발견해 봅시다.|Nakilala nina Simeon at Ana ang Panginoon. Tayo rin ay makakakita ng bakas ng Diyos sa maliliit na sandali ng araw.
“왜 저를 찾으셨나요?” — 아버지 일을 하는 예수님. 우리도 오늘 하루를 하느님 뜻 안에서 살아가기를 구합니다.|Inuna ni Hesus ang gawain ng kaniyang Ama. Hingin natin ang biyayang mamuhay ayon sa kalooban ng Diyos ngayong araw.
“내 마음은 슬픔에 죽게 되었으니, 깨어 있어 함께 기도합시다.” 고통 앞에서도 하느님과 동행하는 기도의 힘을 묵상합니다.|Sa kaniyang pagdadalamhati, hiniling ni Hesus sa mga alagad na samahan siya sa panalangin. Pagnilayan kung paano tayo inilalapit ng panalangin sa Diyos sa panahon ng paghihirap.
고통을 받으시며도 사랑을 포기하지 않으신 주님. 오늘 겪는 작은 고난도 사랑 안에 봉헌해 봅시다.|Kahit nagdurusa, hindi tumigil si Hesus sa pagmamahal. Maiaalay rin natin sa kaniya nang may pag-ibig ang maliliit na hirap ngayong araw.
조롱과 고통 속에서도 참으신 주님. 우리도 받은 상처를 치유하며, 타인을 판단하지 않는 마음을 구합니다.|Tiniis ni Hesus ang pangungutya at sakit. Nawa’y maghilom ang ating mga sugat at matuto tayong makitungo sa kapwa nang hindi nanghuhusga.
우리 죄를 대신 짊어지신 사랑. 오늘의 짐을 주님께 맡기고, 이웃의 짐을 함께 나누어 봅시다.|Dahil sa pag-ibig, pinasan ni Hesus ang bigat ng ating mga kasalanan. Ipagkatiwala natin sa kaniya ang ating mga pasanin at tulungan ang kapwa sa kanila.
“다 이루어졌다.” — 완성된 사랑. 하루의 끝, 모든 것을 하느님께 맡기는 신뢰를 기릅니다.|Sa krus nahahayag ang kabuuan ng pag-ibig ni Hesus. Sa pagtatapos ng araw, matuto tayong ipagkatiwala ang lahat sa Diyos.
무덤이 비어 있음 — 죽음을 이기신 주님. 오늘도 절망 너머의 희망을 품고 살아갑니다.|Walang laman ang libingan dahil dinaig ng Panginoon ang kamatayan. Nawa’y mamuhay tayo ngayon na may pag-asang mas malakas kaysa panghihina ng loob.
“내가 세상 끝날까지 너희와 함께 있겠다.” 혼자가 아님을 기억하며 하루를 시작합니다.|Ipinangako ni Hesus na mananatili siyang kasama natin. Simulan natin ang araw na hindi nakakalimot na hindi tayo nag-iisa.
불과 같은 성령, 담대한 증거. 오늘 필요한 용기와 지혜를 성령께 구합니다.|Tulad ng apoy, pinalakas ng Espiritu Santo ang loob ng mga alagad na magpatotoo. Hingin natin sa kaniya ang tapang at karunungang kailangan natin ngayon.
찬미와 감사로 하느님을 높이신 성모님. 작은 일상 속에서도 감사의 기도를 이어갑니다.|Pinupuri at pinasasalamatan ni Maria ang Diyos. Maglaan tayo ng sandali para magpasalamat sa gitna ng ating mga karaniwang gawain.
모든 성도의 어머니 되신 성모님. 오늘 하루, 성모님의 중보 아래 우리 가족과 이웃을 봉헌합니다.|Si Maria ang ina ng lahat ng mananampalataya. Hilingin natin ngayon ang kaniyang panalangin para sa ating mga pamilya at kapitbahay.
“이는 내 사랑하는 아들.” — 하느님의 사랑 안에서 우리 정체성을 묵상합니다.|Sa pagbibinyag kay Hesus, nahayag na siya ang minamahal na Anak. Pagnilayan natin kung sino tayo sa liwanag ng pag-ibig ng Diyos.
필요한 이들의 간구에 응하신 주님. 오늘도 이웃의 필요에 관심을 기울여 봅시다.|Sa Cana, tumugon si Hesus sa pangangailangan ng kapwa. Tingnan natin kung ano ang kailangan ng mga nasa paligid natin ngayong araw.
“회개하고 복음을 믿으라.” 하루를 새로 시작하는 회개와 소망을 품습니다.|Inaanyayahan tayo ni Hesus na magbagong-loob at maniwala sa Mabuting Balita. Tanggapin natin ang pagbabagong nagbibigay ng pag-asang makapagsimulang muli.
빛 가운데 드러나신 주님의 영광. 어두운 순간에도 빛을 잃지 않도록 믿음을 구합니다.|Ipinakita ng Panginoon ang kaniyang kaluwalhatian sa liwanag. Hingin natin ang pananampalatayang hindi nawawalan ng pag-asa sa madidilim na sandali.
사랑의 성찬, 우리와 함께 하시는 주님. 나눔과 섬김으로 그 사랑을 이어갑니다.|Sa Eukaristiya, nananatili ang Panginoon sa piling natin nang may pag-ibig. Isabuhay natin ang pag-ibig na iyon sa pagbabahagi at paglilingkod.
평균 심박수|Karaniwang tibok ng puso
수면 중 심박수|Tibok ng puso habang natutulog
안정 시 심박수|Tibok ng puso habang nagpapahinga
평균 걸음수|Karaniwang bilang ng hakbang
목표 대비|Progreso tungo sa layunin
하루 간|Karaniwan kada araw
변동폭|Pagkakaiba-iba
총 수면 시간|Kabuuang oras ng tulog
깸 횟수|Mga beses na nagising
취침 규칙성|Pagiging regular ng oras ng pagtulog
아직 데이터가 조금 더 모여야\n심박 메시지를 드릴 수 있어요.|Kailangan pa ng datos para makita ang takbo ng tibok ng puso mo.
산소포화도가 미세하게 떨어진 상태예요.|Bahagyang mas mababa kaysa karaniwan ang mga sukat ng oxygen sa dugo mo.
수면 중 상태를 한 번 점검해보는 게 좋겠어요.|Subukang tingnan ang mga sukat habang natutulog ka.
호흡과 산소 공급이 건강한 범위예요.|Nasa dati mong saklaw ang mga sukat ng oxygen sa dugo mo.
지금의 생활 패턴을 잘 유지해보세요.|Ipagpatuloy ang nakasanayan mong gawain.
산소포화도 변동폭이 큰 편입니다.|Mas pabago-bago kaysa karaniwan ang mga sukat ng oxygen sa dugo mo.
안정이 필요할 수 있어요.|Maaari kang magpahinga sandali.
호흡 리듬이 안정적으로 유지되고 있습니다.|Halos hindi nagbabago ang mga sukat mo.
호흡 리듬이 대체로 안정적입니다.|Kadalasang hindi nagbabago ang mga sukat mo.
요즘 심박수가 평소보다 살짝 높게 나왔어요.|Bahagyang mas mataas kaysa karaniwan ang mga sukat ng tibok ng puso mo nitong mga nakaraang araw.
몸이 조금 피곤한 건 아닌지, 오늘은 천천히 쉬어볼까요?|Kung pagod ka, maaari kang maghinay-hinay ngayong araw.
평균 심박수가 무난하게 유지되고 있어요.|Halos hindi nagbabago ang karaniwang tibok ng puso mo.
지금 페이스 그대로 가도 좋아요.|Ipagpatuloy ang nakasanayan mong ritmo.
쉬고 있을 때 심박수가 평소보다 조금 높아요.|Bahagyang mas mabilis ang tibok ng puso mo kaysa karaniwan habang nagpapahinga.
잠깐 숨 고르고 쉬는 시간을 가져보면 좋겠어요.|Subukang huminto sandali para huminga at magpahinga.
안정 시 심박수가 평소처럼 잘 유지되고 있어요.|Malapit sa dati mong sukat ang tibok ng puso habang nagpapahinga.
몸이 차분한 상태예요.|Halos hindi nagbago ang mga sukat mo.
어젯밤 수면 중 심박 패턴이 평소랑 조금 달랐어요.|Bahagyang naiiba sa karaniwan ang tibok ng puso mo habang natutulog kagabi.
오늘은 무리하지 말고, 몸 신호를 잘 들어봐 주세요.|Maghinay-hinay ngayong araw at pansinin kung ano ang pakiramdam mo.
자는 동안 심박수가 잘 내려갔어요.|Bumagal ang tibok ng puso mo habang natutulog.
몸이 충분히 쉬었다는 신호예요.|Maaaring kaugnay ito ng pagpapahinga.
평소보다 활동량이 크게 적은 날이에요. (-30% 이하)|Hindi bababa sa 30% ang ibinaba ng aktibidad mo ngayon kumpara sa karaniwan.
오늘 활동량이 평소보다 줄었어요. (-10% ~ -30%)|Mas mababa nang 10–30% sa karaniwan ang aktibidad mo ngayon.
평소와 비슷한 활동량이에요. (±10% 이내)|Malapit sa nakasanayan ang aktibidad mo (hanggang 10% ang pagkakaiba).
평소보다 많이 움직였어요!\n활동량이 증가했습니다. (+10% 이상)|Mas aktibo ka ngayon, nang hindi bababa sa 10% kumpara sa dati.
달성률이 낮습니다.\n컨디션이 좋지 않았을 수 있어요. (60% 미만)|Wala pang 60% ng target mong aktibidad ngayong araw ang naabot mo.
오늘 활동 목표를 달성했어요! (100% 이상)\n수고 많았어요.|Naabot mo ang target sa aktibidad ngayong araw. Mahusay!
평소보다 수면시간이 줄었어요.|Mas maikli kaysa karaniwan ang tulog mo.
컨디션에 영향을 줄 수 있습니다.|Maaaring mapansin mo ang pagkakaiba sa pakiramdam mo ngayong araw.
총수면시간이 충분해요.|Mahaba ang naitala mong oras ng pagtulog.
오늘 컨디션이 좋을 가능성이 높아요.|Maaaring mas magaan ang pakiramdam mo ngayong araw.
총수면시간이 평소와 비슷해요.|Halos kasingtagal ng dati ang tulog mo.
밤에 깨는 횟수가 늘었어요.|Mas madalas kang nagising kaysa karaniwan.
수면 안정성이 떨어진 신호입니다.|Maaaring mas naputol-putol ang tulog mo.
평소보다 뒤척임이 조금 많았어요.|Mas madalas kang gumalaw habang natutulog kaysa dati.
밤 동안 거의 깨지 않으셨어요.|Bihira kang nagising sa magdamag.
깊고 안정적인 수면이었어요.|Mahaba ang panahong naitalang malalim ang tulog mo.
취침 시간이 불규칙해지고 있어요.|Paiba-iba na ang oras ng pagtulog mo.
취침 패턴이 잘 유지되고 있어요.|Halos pare-pareho ang oras ng pagtulog mo.
야간 HRV|HRV sa gabi
메시지를 불러오고 있어요...|Nilo-load ang mga obserbasyon…
메시지를 불러오지 못했어요.|Hindi na-load ang mga obserbasyon mo.
잠시 후 다시 확인해 주세요.|Tingnan ulit mamaya.
조금 더 모이면 알려드릴게요.|May makikita ka pang impormasyon kapag sapat na ang datos.
(알 수 없음)|(Hindi matukoy)
홈|Home
요약|Pangkalahatang tingin
건강 상태|Kalagayan ng kalusugan
상태|Kalagayan
알림|Mga abiso
알림이 없습니다.|Walang abiso.
미확인 알림|Mga abisong hindi pa nababasa
건|item
기관 연결|Mga koneksyon sa pangangalaga
보호자/기관 연결|Mga tagapag-alaga at serbisyo
담당 생활지원사와 보호자 연결 정보를 표시합니다.|Tingnan ang mga detalye sa pakikipag-ugnayan sa iyong tagapag-alaga at kawani ng serbisyo.
기기 상태|Kalagayan ng device
반지 상태|Kalagayan ng singsing
배터리, 연결 상태, 펌웨어 버전을 표시합니다.|Tingnan ang baterya, koneksyon, at bersiyon ng firmware.
컨디션 점검|Kumustahin ang pakiramdam mo
재연결 중|Muling kumokonekta
연결 확인|Suriin ang koneksyon
트렌드|Mga pagbabago
긴급 연락|Mga emergency contact
묵주기도 화면에서 손가락을 두드리며 기도하시면, 오늘의 묵상을 마음에 새기는 시간이 됩니다.|Habang nagdarasal ng Rosaryo, i-tap para magbilang at maglaan ng sandali sa pagninilay sa misteryo ngayong araw.
오늘의 심박 메시지|Obserbasyon sa tibok ng puso ngayong araw
오늘의 건강 메세지|Obserbasyon sa kalusugan ngayong araw
평균 총 수면시간|Karaniwang kabuuang oras ng tulog
평균 깸 시간|Karaniwang oras na gising
평균 얕은수면시간|Karaniwang oras ng mababaw na tulog
평균 렘수면 시간|Karaniwang oras ng tulog na REM
평균 깊은수면시간|Karaniwang oras ng malalim na tulog
유효한 측정값을 받지 못했습니다.|Walang natanggap na wastong sukat.
지원하지 않는 측정입니다.|Hindi sinusuportahan ang pagsukat na ito.
어젯밤 회복 데이터가 아직 없어요.\n수면 후 다시 확인보면 좋아요.|Wala pang datos sa pagbawi ng lakas kagabi. Tingnan ulit pagkatapos mong matulog.
지난 2주 평균과 비교할 HRV 데이터가 아직 없어요.|Hindi pa sapat ang datos ng HRV para maihambing sa karaniwan sa nakalipas na dalawang linggo.
최근 2주 평균보다 회복 여력이 조금 떨어졌어요.|Bahagyang mas mababa sa karaniwan sa nakalipas na dalawang linggo ang sukat ng pagbawi ng lakas.
잠깐 쉬어가도 괜찮아요.|Maaari kang magpahinga sandali.
스트레스 반응이 무난하게 조절되고 있어요.|Halos hindi nagbabago ang mga sukat ng stress mo.
지금 리듬 그대로 가도 좋아요.|Ipagpatuloy ang nakasanayan mong ritmo.
휴식이 잘 받아들여지고 있어요.|Mukhang nakatutulong ang pagpapahinga mo.
회복력이 올라가는 중이에요.|Tumataas ang sukat ng pagbawi ng lakas.
어젯밤 회복이 평소보다 낮았어요.|Mas mababa kaysa karaniwan ang sukat ng pagbawi ng lakas kagabi.
오늘은 가볍게 움직이는 게 좋아요.|Subukang gumalaw nang banayad ngayong araw.
회복 지표가 며칠째 내려가고 있어요.|Ilang araw nang bumababa ang sukat ng pagbawi ng lakas.
수면·휴식 패턴을 한번 점검해볼까요?|Subukang balikan ang nakasanayan mong oras ng tulog at pahinga.
어제보다 회복 지표가 조금 낮아졌어요.|Bahagyang mas mababa ang sukat ng pagbawi ng lakas kaysa kahapon.
오늘은 무리하지 않는 게 좋겠어요.|Maaaring makatulong ang paghinay-hinay ngayong araw.
회복 신호가 좋아 보여요.|Tumaas ang sukat ng pagbawi ng lakas.
오늘 컨디션을 기대해도 괜찮아요.|Maaaring mas magaan ang pakiramdam mo ngayong araw.
어젯밤 회복이 평소랑 비슷해요.|Malapit sa karaniwan ang sukat ng pagbawi ng lakas kagabi.
지금 생활 패턴을 유지해보세요.|Ipagpatuloy ang nakasanayan mong gawain.
이번 주|Ngayong linggo
이번 달|Ngayong buwan
최근 3개월|Nakalipas na tatlong buwan
평소보다 낮은 편이라 몸이 편안했을 수 있어요.|Mas mababa ito kaysa karaniwan at maaaring kaugnay ng pahinga.
무난하게 유지되고 있어요.|Halos hindi nagbabago ang mga sukat.
조금 활발한 편이에요. 충분히 쉬어주세요.|Bahagyang mas mataas ang sukat. Maglaan ng oras para magpahinga.
평소보다 높은 편이라 오늘은 천천히 쉬어볼까요?|Mas mataas ito kaysa karaniwan. Maaari kang maghinay-hinay ngayong araw.
휴식이 잘 된 순간이에요.|Maaaring ito ang isang panahong nagpapahinga ka.
몸이 차분해진 구간이 있었어요.|May panahong mas mababa ang mga sukat.
활동이나 긴장이 있었을 수 있어요.|Maaaring may kaugnayan ang aktibidad o tensiyon.
가벼운 운동이나 스트레스 때 흔히 나오는 수준이에요.|Maaari itong makita habang magaan ang ehersisyo o kapag may stress.
크게 벗어나지 않은 범위예요.|Malapit sa karaniwang saklaw ang sukat.
조금만 더 움직여볼까요?|Kaunting galaw pa at mas mapapalapit ka sa target mo.
아주 활발하게 움직인 하루였어요.|Naging aktibo ka ngayong araw.
미사 · 말씀|Misa at Salita ng Diyos
확인|Kumpirmahin
동의|Sumasang-ayon ako
수락|Tanggapin
이전 날|Nakaraang araw
다음 날|Susunod na araw
''';

const filPatterns = r'''
{1}: average {2} bpm|{1}: karaniwang {2} bpm
{1}: lowest {2} bpm|{1}: pinakamababa, {2} bpm
{1}: highest {2} bpm|{1}: pinakamataas, {2} bpm
{1}: no heart rate data yet.|{1}: Wala pang tala ng tibok ng puso.
You reached about {1}% of your goal today.|Naabot mo ang humigit-kumulang {1}% ng layunin mo ngayong araw.
You reached about {1}% of your goal today!|Naabot mo ang humigit-kumulang {1}% ng layunin mo ngayong araw!
Couldn’t open email. Write to {1} directly.|Hindi mabuksan ang email app. Magpadala ng mensahe sa {1}.
{1}:00|{1}:00
Goal: {1} steps|Layunin: {1} hakbang
Couldn’t disconnect the ring.|Hindi madiskonekta ang singsing.
Couldn’t load the data.|Hindi ma-load ang datos.
Automatic interval: {1} min|Awtomatikong pagsukat kada {1} min
{1} min|{1} min
{1} min ago|{1} min na ang nakalipas
{1} h ago|{1} oras na ang nakalipas
{1} h {2} min ago|{1} oras at {2} min na ang nakalipas
Yesterday|Kahapon
{1} days ago|{1} araw na ang nakalipas
{1} h {2} min|{1} oras at {2} min
Average: {1} h {2} min|Karaniwan: {1} oras at {2} min
Bedtime {1} · Wake-up {2}|Natulog {1} · Gumising {2}
Charging · {1}|Nagcha-charge · {1}
Reconnecting to {1}…|Muling kumokonekta sa {1}…
Connected to {1}|Nakakonekta sa {1}
{1}\nPlease wait a moment.|{1}\nSandali lang.
Heart rate: {1}|Tibok ng puso: {1}
Blood oxygen: {1}|Oksiheno sa dugo: {1}
Ring-estimated stress score: {1} pts|Iskor ng stress ayon sa singsing: {1} puntos
Version {1} ({2})|Bersyon {1} ({2})
1 decade|1 dekada
{1} decades|{1} dekada
Offer your {1} for World Youth Day Seoul 2027?|Iaalay ba ang iyong {1} para sa World Youth Day Seoul 2027?
Your offering of {1} was sent. Thank you.|Naipadala ang iyong alay na {1}. Salamat.
Five reflections: {1}|Limang pagninilay: {1}
Focus on reflection {1} today.|Pagtuunan ang pagninilay bilang {1} ngayong araw.
''';
