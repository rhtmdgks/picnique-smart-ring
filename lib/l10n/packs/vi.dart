const viMessages = r'''
목표 편집|Sửa mục tiêu
일일 활동 목표|Mục tiêu hoạt động hằng ngày
저장|Lưu
정수를 입력해 주세요 ({min}~{max}).|Nhập số nguyên từ {min} đến {max}.
{min}~{max} km를 소수 둘째 자리까지 입력해 주세요.|Nhập từ {min} đến {max} km, với tối đa hai chữ số thập phân.
목표를 저장하지 못했어요.|Không lưu được mục tiêu của bạn.
측정 데이터|Dữ liệu đo đã ghi
다음 {slot}에는 이전과 비슷한 조건에서 재보세요.|Lần đo {slot} tới, hãy thử đo trong điều kiện tương tự.
다음 {slot} 측정에 당시 하던 일을 같이 기록해 보세요.|Lần đo {slot} tới, hãy ghi lại bạn đang làm gì khi đo.
3일 연속 {slot} 산소포화도가 이전보다 높았어요.|Chỉ số oxy trong máu vào {slot} cao hơn trước trong 3 ngày liên tiếp.
3일 연속 {slot} 산소포화도가 이전보다 낮았어요.|Chỉ số oxy trong máu vào {slot} thấp hơn trước trong 3 ngày liên tiếp.
최근 3일 평균 {value} · 차이 {diff} · {n}회|Trung bình 3 ngày: {value} · Chênh lệch: {diff} · {n} lần đo
수면 인사이트|Nhận xét về giấc ngủ
활동 인사이트|Nhận xét về vận động
{h}시간 {m}분|{h} giờ {m} phút
{n}걸음|{n} bước
이전 기록보다 {value} 적었어요.|Ít hơn {value} so với những lần ghi trước.
이전 기록보다 {value} 많았어요.|Nhiều hơn {value} so với những lần ghi trước.
비교할 야간 수면 기록이 없어요.|Chưa có bản ghi giấc ngủ ban đêm để so sánh.
비교할 하루 걸음 기록이 없어요.|Chưa có tổng số bước trong ngày để so sánh.
이 날짜에 기록된 {value}|Ghi nhận vào ngày này: {value}
비교에 사용할 앞선 기록이 더 필요해요.|Cần thêm bản ghi trước đó để so sánh.
최근 14일 중 비교 가능 {n}일 · 최소 5일 필요|{n} ngày có thể so sánh trong 14 ngày qua · Cần ít nhất 5 ngày
선택 기록 {value} · 이전 {n}일 중앙값 {baseline}|Bản ghi đã chọn: {value} · Trung vị của {n} ngày trước: {baseline}
다음 취침 계획을 잡을 때 평소 수면 시간과 다음 기상 시각을 함께 참고해 보세요.|Khi lên kế hoạch đi ngủ, hãy xem bạn thường ngủ bao lâu và lần tới cần thức dậy lúc mấy giờ.
잠든 시각과 일어난 시각을 함께 보면 어느 쪽이 달라졌는지 확인할 수 있어요.|So sánh giờ ngủ và giờ thức dậy để biết mốc nào đã thay đổi.
비슷한 일정의 하루를 골라 날짜별 걸음수를 비교해 보세요.|Chọn một ngày có lịch sinh hoạt tương tự rồi so sánh tổng số bước.
언어|Ngôn ngữ
시스템 설정 따르기|Theo cài đặt thiết bị
휴대폰의 앱 언어 또는 시스템 언어를 사용합니다.|Dùng ngôn ngữ đã đặt cho ứng dụng hoặc điện thoại.
언어 설정을 저장하지 못했습니다.|Không lưu được cài đặt ngôn ngữ.
가톨릭|Đức tin
헬스케어|Sức khỏe
설정|Cài đặt
시스템 설정|Cài đặt hệ thống
개인정보 처리방침|Chính sách quyền riêng tư
서비스 이용약관|Điều khoản dịch vụ
문의하기|Liên hệ
앱 정보|Giới thiệu ứng dụng
버그 신고|Báo cáo sự cố
건강 모니터링 설정|Theo dõi sức khỏe
배터리·충전 알림|Thông báo pin và sạc
Apple 건강|Sức khỏe Apple
펌웨어 업데이트|Cập nhật firmware
측정 범위|Khoảng giá trị đo
일별 측정 범위|Khoảng giá trị đo theo ngày
주별 측정 범위|Khoảng giá trị đo theo tuần
이전 측정|Lần đo trước
다음 측정|Lần đo sau
기록된 밤 평균|Trung bình mỗi đêm có bản ghi
이전 수면 구간|Đoạn ngủ trước
다음 수면 구간|Đoạn ngủ tiếp theo
{time}에 일어났어요|Bạn đã thức dậy lúc {time}.
MAC 주소|Địa chỉ MAC
수면 단계|Các giai đoạn ngủ
최근 측정|Lần đo gần nhất
심박 인사이트|Nhận xét về nhịp tim
혈중산소 인사이트|Nhận xét về oxy trong máu
점|điểm
%p|điểm phần trăm
링 추정 점수|Điểm ước tính từ nhẫn
링 추정 스트레스 점수|Điểm căng thẳng do nhẫn ước tính
{slot} 평균이 내 이전 기록보다 {diff} 높았어요.|Trung bình vào {slot} cao hơn {diff} so với mức trước đây trong cùng khung giờ.
{slot} 평균이 내 이전 기록보다 {diff} 낮았어요.|Trung bình vào {slot} thấp hơn {diff} so với mức trước đây trong cùng khung giờ.
선택일 평균 {value} · 측정 {n}회|Ngày đã chọn: trung bình {value} · {n} lần đo
같은 시간대 {days}일의 중앙값 {value} · 측정 {n}회|Trung vị của các giá trị trung bình trong {days} ngày trước: {value} · {n} lần đo
기록한 {days}일 모두 {late} 평균이 더 높았어요.|Trung bình vào {late} cao hơn trong cả {days} ngày có đủ hai khung giờ.
기록한 {days}일 모두 {late} 평균이 더 낮았어요.|Trung bình vào {late} thấp hơn trong cả {days} ngày có đủ hai khung giờ.
{days}일 중 {n}일, {late} 평균이 더 높았어요.|Trung bình vào {late} cao hơn trong {n}/{days} ngày có đủ hai khung giờ.
{days}일 중 {n}일, {late} 평균이 더 낮았어요.|Trung bình vào {late} thấp hơn trong {n}/{days} ngày có đủ hai khung giờ.
날짜별 차이의 중앙값 {diff} · 측정 {n}회|Trung vị chênh lệch giữa hai khung giờ: {diff} · {n} lần đo
비교 기록 {dates}|Các lần đo dùng để so sánh: {dates}
앱 자동 측정|Các lần đo tự động của ứng dụng
직접 측정|Các lần đo thủ công
오전|Sáng
오후|Chiều
측정 {n}회|Số lần đo: {n}
이 기간의 측정 {n}회로 계산했어요.|Tính từ {n} lần đo trong khoảng thời gian này.
처음 관측된 시각|Thời điểm ghi nhận đầu tiên
처음 관측된 기간|Khoảng thời gian ghi nhận đầu tiên
측정 요약|Tóm tắt kết quả đo
건강 지표|Chỉ số sức khỏe
일상 기록|Nhật ký hằng ngày
기기 관리|Cài đặt thiết bị
앱 관리|Cài đặt ứng dụng
건강 요약|Tổng quan sức khỏe
날짜 선택|Chọn ngày
이전 달|Tháng trước
다음 달|Tháng sau
닫기|Đóng
스마트링이 연결된 뒤 다시 새로고침해 주세요.|Kết nối nhẫn rồi làm mới lại.
다른 스마트링 작업이 끝난 뒤 다시 새로고침해 주세요.|Chờ nhẫn hoàn tất tác vụ hiện tại rồi làm mới lại.
스마트링 기록을 가져오지 못했습니다.|Không cập nhật được lịch sử trên nhẫn.
차트|Biểu đồ
뒤로|Quay lại
저장된 기록을 불러오지 못했어요.|Không tải được các kết quả đo đã lưu.
기록된 현지 시각|Giờ địa phương lúc ghi nhận
이 날짜에 기록된 활동이 없어요.|Không có hoạt động nào được ghi lại vào ngày này.
이 날짜의 시간대별 활동 기록이 없어요.|Ngày này không có dữ liệu vận động theo khung giờ.
불러오는 중|Đang tải
새로고침|Làm mới
기도 기록을 저장하지 못했습니다.|Không lưu được lần cầu nguyện.
기록 시작|Bắt đầu ghi
기록 마치기|Kết thúc ghi
1단 추가|Thêm một chục kinh
스마트링 연결|Kết nối nhẫn thông minh
스마트링|Nhẫn thông minh
연결하기|Kết nối
연결 끊기|Ngắt kết nối
스마트링 연결을 끊었습니다.|Đã ngắt kết nối với nhẫn.
스마트링 검색 중|Đang tìm nhẫn thông minh
스마트링 연결 중|Đang kết nối với nhẫn
연결 준비 중|Đang chuẩn bị kết nối
이전 연결 정리가 끝나면 자동으로 연결해요.|Ứng dụng sẽ tự kết nối sau khi đóng kết nối trước.
이전 연결을 정리하지 못했어요. 잠시 후 다시 시도해 주세요.|Không thể đóng kết nối trước. Vui lòng thử lại sau giây lát.
스마트링을 찾았어요|Đã tìm thấy nhẫn
탐색을 마쳤어요|Đã tìm xong
주변 기기 탐색|Thiết bị ở gần
스마트링 검색 오류|Lỗi tìm nhẫn
스마트링 검색이 끝났는지 확인하지 못했어요. 다시 탐색해 주세요.|Không xác nhận được quá trình tìm kiếm đã hoàn tất. Hãy tìm lại.
주변 기기 UUID|UUID của thiết bị ngoại vi
기기 ID|ID thiết bị
연결할 스마트링을 선택해 주세요|Chọn nhẫn thông minh muốn kết nối
탐색 중|Đang tìm
다시 탐색|Tìm lại
주변 스마트링을 찾고 있어요|Đang tìm nhẫn ở gần…
아직 발견된 스마트링이 없어요|Chưa tìm thấy nhẫn nào.
최근 연결한 기기|Đã kết nối gần đây
최근 연결된 기기|Đã kết nối gần đây
연결됨|Đã kết nối
연결된 스마트링|Nhẫn đã kết nối
연결된 스마트링 없음|Chưa kết nối nhẫn
자동 재연결 대기|Đang chờ kết nối lại
(이름 없음)|(Thiết bị không có tên)
유효한 기기 주소가 없습니다.|Thiết bị này không có địa chỉ hợp lệ.
스마트링과 연결하고 있어요|Đang kết nối với nhẫn của bạn…
반지가 가까이 있는지 확인한 뒤\n잠시만 기다려 주세요|Đặt nhẫn ở gần và chờ một lát.
연결이 끝나면 건강 데이터를\n바로 확인할 수 있어요|Bạn có thể xem dữ liệu sức khỏe ngay khi nhẫn kết nối.
로그아웃|Đăng xuất
알림 권한이 필요합니다. 설정에서 알림을 허용해 주세요.|Cho phép thông báo trong cài đặt điện thoại.
블루투스를 켠 뒤 다시 검색해 주세요.|Bật Bluetooth rồi tìm lại.
설정에서 이 앱의 블루투스 권한을 허용해 주세요.|Cho phép ứng dụng sử dụng Bluetooth trong Cài đặt.
이 기기는 블루투스 스마트링 연결을 지원하지 않습니다.|Thiết bị này không hỗ trợ kết nối nhẫn thông minh qua Bluetooth.
블루투스가 준비되지 않았습니다. 다시 검색해 주세요.|Bluetooth chưa sẵn sàng. Hãy tìm lại.
스마트링 검색을 시작하지 못했어요. 블루투스 상태를 확인해 주세요.|Không bắt đầu tìm được. Kiểm tra Bluetooth rồi thử lại.
설정에서 앱의 주변 기기 권한을 허용해 주세요.|Cho phép truy cập thiết bị ở gần trong Cài đặt.
스마트링 검색을 위해 위치 권한을 허용해 주세요.|Cho phép truy cập vị trí để tìm nhẫn.
블루투스·근처 기기 권한을 허용한 뒤 다시 시도해 주세요.|Cấp quyền Bluetooth và quyền truy cập thiết bị ở gần rồi thử lại.
위치 서비스를 켜고 권한을 허용한 뒤 다시 시도해 주세요.|Bật dịch vụ vị trí, cấp quyền truy cập rồi thử lại.
블루투스 탐색을 시작하지 못했어요. 권한 설정을 확인해 주세요.|Không tìm được thiết bị. Hãy kiểm tra quyền Bluetooth.
연결에 실패했습니다. 다시 시도해 주세요.|Không kết nối được. Hãy thử lại.
연결에 실패했습니다. 다시 검색해 주세요.|Không kết nối được. Hãy tìm lại.
최신 데이터를 동기화하고 있습니다…|Đang đồng bộ dữ liệu mới nhất…
기기가 연결되지 않았습니다.\n연결 후 현재 데이터로 갱신됩니다.|Chưa kết nối nhẫn. Hãy kết nối để xem dữ liệu mới nhất.
심박수|Nhịp tim
혈중 산소 포화도|Độ bão hòa oxy trong máu
혈중산소포화도|Độ bão hòa oxy trong máu
혈중산소|Oxy trong máu
산소포화도|Chỉ số oxy trong máu
스트레스|Căng thẳng
수면|Giấc ngủ
활동|Vận động
걸음수|Số bước
걸음|bước
거리|Quãng đường
칼로리|Calo
배터리|Pin
충전 중|Đang sạc
배터리 조회 중…|Đang kiểm tra pin…
배터리 —|Pin —
데이터 없음|Chưa có dữ liệu
측정 데이터 없음|Chưa có kết quả đo
수면 데이터 없음|Chưa có dữ liệu giấc ngủ
지난 밤 수면 없음|Đêm qua không có bản ghi giấc ngủ
불러오기 오류|Không tải được dữ liệu
대기 중|Đang chờ…
방금 전|Vừa xong
오늘|Hôm nay
평균|Trung bình
최소|Thấp nhất
최대|Cao nhất
수면 점수|Điểm giấc ngủ
점수|điểm
얕은 수면|Ngủ nông
렘 수면|Giấc ngủ REM
깊은 수면|Ngủ sâu
깸|Thức
깨어|Thức
깊은|Sâu
얕은|Nông
안정|Ổn định
주의|Lưu ý
경고|Cảnh báo
위험|Nguy cơ cao
심각|Nghiêm trọng
80% 미만 주의|Dưới 80% · lưu ý
80% 미만 · 주의|Dưới 80% · lưu ý
90% 이상|Từ 90% trở lên
1일|1 ngày
1주|1 tuần
1개월|1 tháng
3개월|3 tháng
측정하기|Đo ngay
실시간 데이터|Dữ liệu trực tiếp
측정이 끝날 때까지 손가락을 가만히 두세요.|Giữ ngón tay yên cho đến khi đo xong.
측정 중 받은 값|Giá trị đã nhận
일부 자동 측정 기록을 아직 확인하지 못했어요.|Một số kết quả đo tự động vẫn chưa được xác nhận.
동기화 대기 중|Đang chờ đồng bộ
동기화가 끝나면 자동으로 측정해요.|Phép đo sẽ tự bắt đầu khi đồng bộ xong.
동기화가 아직 진행 중이에요. 완료 후 다시 측정해 주세요.|Đồng bộ vẫn đang diễn ra. Hãy đo lại khi đồng bộ xong.
측정 중…|Đang đo…
측정 완료|Đã đo xong
스마트링이 연결되어 있지 않아요.\n설정에서 반지 연결을 확인해 주세요.|Nhẫn chưa kết nối. Kiểm tra kết nối trong Cài đặt.
반지 연결·준비가 완료된 후 측정해 주세요.\n잠시 후 다시 시도해 주세요.|Chờ nhẫn kết nối và sẵn sàng rồi thử lại.
산소포화도 측정 중…\n약 20~40초 걸려요.\n손가락을 움직이지 마세요.|Đang đo oxy trong máu… Giữ yên ngón tay khoảng 20–40 giây.
심박수 측정 중…\n약 10~30초 걸려요.\n손가락을 움직이지 마세요.|Đang đo nhịp tim… Giữ yên ngón tay khoảng 10–30 giây.
스트레스 측정 중…\n약 20~40초 걸려요.\n손가락을 움직이지 마세요.|Đang đo mức căng thẳng… Giữ yên ngón tay khoảng 20–40 giây.
스트레스 측정 중…\n약 20~60초 걸릴 수 있어요.\n반지를 꽉 끼우고 손가락을 움직이지 마세요.|Đang đo mức căng thẳng… Đeo nhẫn vừa khít và giữ yên ngón tay khoảng 20–60 giây.
측정 중 문제가 발생했어요.\n잠시 후 다시 시도해 주세요.|Không hoàn tất được phép đo. Hãy thử lại sau ít phút.
심박수 자동 측정 간격|Khoảng cách giữa các lần đo nhịp tim tự động
기본값 60분|Mặc định: 60 phút
기본 60분 (장치 확인 전)|Mặc định: 60 phút (chưa xác nhận)
60분 고정 (장치 확인 전)|Cố định ở 60 phút (chưa xác nhận)
걸음수 · 수면 · 활동|Số bước, giấc ngủ và vận động
제공 SDK의 해당 항목 켜기/끄기 설정 명세가 없어 변경하지 않습니다.|Nhẫn không có tùy chọn bật hoặc tắt các mục này.
장치 설정 다시 읽기|Tải lại cài đặt của nhẫn
스마트링 연결을 확인하거나 다른 작업이 끝난 뒤 다시 시도해 주세요.|Kiểm tra kết nối của nhẫn hoặc chờ tác vụ hiện tại hoàn tất.
스마트링 연결이 바뀌었습니다. 다시 시도해 주세요.|Kết nối của nhẫn đã thay đổi. Hãy thử lại.
스마트링이 요청한 설정을 적용하지 않았습니다. 장치 설정을 다시 읽어 주세요.|Nhẫn chưa áp dụng thay đổi. Hãy tải lại cài đặt.
묵주기도|Kinh Mân Côi
반지로 기도 단수를 기록하세요.|Dùng nhẫn để đếm số chục Kinh Mân Côi.
묵주기도 단수기도|Lần chuỗi Mân Côi và đếm số chục kinh
가톨릭정보|Tài nguyên Công giáo
가톨릭 정보|Tài nguyên Công giáo
매일미사·성경·성가 등 모아보기|Thánh lễ hằng ngày, Kinh Thánh và thánh ca
오늘의 신비|Các mầu nhiệm hôm nay
오늘의 묵상과 성경 구절|Suy niệm và Lời Chúa hôm nay
오늘의 묵상|Suy niệm hôm nay
기도 기록|Nhật ký cầu nguyện
묵주기도 통계와 기록|Nhật ký và thống kê lần chuỗi Mân Côi
묵주기도 통계|Thống kê lần chuỗi Mân Côi
단|chục kinh
봉헌하기|Dâng lời cầu nguyện
WYD 봉헌하기|Dâng lời cầu nguyện cho WYD
취소|Hủy
기도 기록을 먼저 마쳐 주세요.|Hãy kết thúc phiên ghi cầu nguyện trước.
봉헌할 기도 기록이 없습니다.\n기도를 기록한 뒤 다시 시도해 주세요.|Chưa có lời cầu nguyện để dâng. Hãy ghi một lần cầu nguyện rồi thử lại.
봉헌 처리에 실패했습니다. 다시 시도해 주세요.|Không gửi được lời cầu nguyện bạn dâng. Hãy thử lại.
봉헌 처리 중 오류가 발생했습니다.|Không gửi được lời cầu nguyện bạn dâng.
스마트링 연결 후 기록을 시작해 주세요.|Kết nối nhẫn trước khi bắt đầu ghi.
기록을 중단하시려면 클릭하세요.|Chạm để dừng ghi.
기록을 시작하시려면 클릭하세요.|Chạm để bắt đầu ghi.
매일미사|Thánh lễ hằng ngày
오늘의 전례와 복음|Phụng vụ và Tin Mừng hôm nay
가톨릭 성경|Kinh Thánh Công giáo
한국천주교회 공식 성경|Bản Kinh Thánh chính thức của Giáo hội Công giáo Hàn Quốc (tiếng Hàn)
가톨릭 성가|Thánh ca Công giáo
전례 성가 모음|Tuyển tập thánh ca phụng vụ
기도 · 묵상|Cầu nguyện và suy niệm
기도문|Các kinh nguyện
교회 기도문 모음|Tuyển tập kinh nguyện Công giáo
거룩한 독서|Đọc sách thiêng liêng
영성 독서 플레이리스트|Danh sách phát bài đọc thiêng liêng
말씀을 먹어라|Hãy ăn Lời Chúa
김인호 YouTube 채널|Kênh YouTube của Kim In-ho
미디어 · 커뮤니티|Truyền thông và cộng đồng
평화방송(PBC)|Đài Phát thanh Hòa bình (PBC)
가톨릭 공영방송|Kênh truyền thông Công giáo
세계 청년의 날 커뮤니티|Cộng đồng Ngày Giới trẻ Thế giới
매일미사·성경·성가·기도문을 한곳에서|Thánh lễ hằng ngày, Kinh Thánh, thánh ca và kinh nguyện trong một nơi
WYD 커뮤니티|Cộng đồng WYD
WYD 커뮤니티 기능은 준비 중입니다.|Tính năng cộng đồng WYD sắp ra mắt.
연결된 반지의 버전을 확인하는 중입니다.|Đang kiểm tra firmware của nhẫn đã kết nối…
반지 버전 확인 중|Đang kiểm tra phiên bản firmware
반지 업데이트|Cập nhật nhẫn
공식 업데이트 확인|Kiểm tra bản cập nhật chính thức
공식 펌웨어를 확인하고 있어요.|Đang kiểm tra firmware chính thức…
설치할 새 버전이 있어요.|Đã có phiên bản mới để cài đặt.
이 반지는 최신 버전이에요.|Nhẫn của bạn đang dùng phiên bản mới nhất.
공식 펌웨어를 내려받고 확인하고 있어요.|Đang tải xuống và kiểm tra firmware chính thức…
반지에 펌웨어를 전송하고 있어요.|Đang chuyển firmware sang nhẫn…
반지가 다시 연결되면 설치된 버전을 확인해요.|Ứng dụng sẽ kiểm tra phiên bản đã cài khi nhẫn kết nối lại.
새 펌웨어 버전을 확인했어요.|Đã xác nhận nhẫn đang dùng phiên bản firmware mới.
업데이트를 확인하지 못했어요. 연결과 공식 펌웨어 정보를 확인해 주세요.|Không kiểm tra được bản cập nhật. Hãy kiểm tra kết nối và thông tin firmware của nhà sản xuất.
설치 결과를 확인하지 못했어요. 반지를 다시 연결한 후 버전을 확인해 주세요. 다시 설치하지 마세요.|Chưa xác nhận được kết quả cài đặt. Hãy kết nối lại nhẫn rồi kiểm tra phiên bản đã cài. Không cài lại bản cập nhật.
다른 반지 작업이 끝나면 다시 시도해 주세요.|Hãy thử lại khi nhẫn hoàn tất tác vụ hiện tại.
이 앱에는 이 기기에 필요한 업데이트 모듈이 없어요.|Ứng dụng này không có mô-đun cập nhật cần thiết cho thiết bị của bạn.
업데이트하려면 반지 배터리가 50% 이상이어야 해요.|Hãy sạc nhẫn đến ít nhất 50% trước khi cập nhật.
설치를 시작한 후에는 취소할 수 없어요. 앱을 열어 두고 반지를 휴대폰 가까이에 두세요.|Không thể hủy sau khi bắt đầu cài đặt. Hãy giữ ứng dụng mở và đặt nhẫn gần điện thoại.
설치할 버전|Phiên bản sẽ cài
설치된 버전 확인|Kiểm tra phiên bản đã cài
설치 전 확인|Trước khi cài đặt
설치가 거부되었어요. 반지 상태와 업데이트 모듈을 확인해 주세요.|Yêu cầu cài đặt bị từ chối. Hãy kiểm tra trạng thái của nhẫn và mô-đun cập nhật.
반지 소프트웨어|Phần mềm của nhẫn
이 반지에 설치할 더 최신의 공식 업데이트가 없어요.|Không có bản cập nhật chính thức nào mới hơn dành cho nhẫn này.
설치 결과가 확인되기 전에는 반지의 다른 기능을 사용할 수 없어요. 버전 확인이 계속 실패하면 고객지원에 문의해 주세요.|Các tính năng khác của nhẫn sẽ tạm thời không dùng được cho đến khi xác nhận kết quả cài đặt. Nếu vẫn không kiểm tra được phiên bản, hãy liên hệ bộ phận hỗ trợ khách hàng.
제조사 서버에는 반지 모델명만 보내요. 건강 기록은 보내지 않아요.|Ứng dụng chỉ gửi tên mẫu nhẫn đến máy chủ của nhà sản xuất, không gửi dữ liệu sức khỏe của bạn.
현재 펌웨어|Firmware hiện tại
하드웨어 리비전|Bản sửa đổi phần cứng
업데이트 가능 여부 확인|Kiểm tra bản cập nhật
업데이트 설치|Cài đặt bản cập nhật
반지 연결 설정|Cài đặt kết nối nhẫn
이 환경에서는 펌웨어 업데이트를 지원하지 않습니다.|Thiết lập này không hỗ trợ cập nhật firmware.
반지를 연결한 뒤 다시 확인해 주세요.|Kết nối nhẫn rồi kiểm tra lại.
이전 버전 확인을 마칠 때까지 기다려 주세요.|Chờ lần kiểm tra hiện tại hoàn tất.
반지 연결이 변경되었습니다. 다시 확인해 주세요.|Kết nối của nhẫn đã thay đổi. Hãy kiểm tra lại.
반지 버전을 읽지 못했습니다. 연결을 확인한 뒤 다시 시도해 주세요.|Không đọc được phiên bản firmware. Kiểm tra kết nối rồi thử lại.
반지가 필요한 버전 정보를 제공하지 않아 설치할 수 없습니다.|Nhẫn không cung cấp thông tin phiên bản cần thiết để cài bản cập nhật.
이 반지에 맞는 제조사 공식 업데이트를 확인하지 못해 설치할 수 없습니다.|Không xác minh được bản cập nhật chính thức dành cho nhẫn này.
반지를 연결한 뒤 버전을 확인할 수 있습니다.|Kết nối nhẫn để xem phiên bản firmware.
연결된 반지의 버전과 업데이트 가능 여부를 확인해 주세요.|Kiểm tra phiên bản firmware của nhẫn và các bản cập nhật hiện có.
문서를 불러오지 못했습니다.|Không mở được tài liệu.
공식 문서는 한국어로 제공됩니다.|Tài liệu chính thức được cung cấp bằng tiếng Hàn.
문의 이메일|Email hỗ trợ
이메일 보내기|Gửi email
서비스 이용·기기 연결·개인정보 등 문의 사항이 있으시면 아래 이메일로 연락해 주세요.|Hãy gửi email cho chúng tôi nếu cần hỗ trợ về ứng dụng, kết nối nhẫn hoặc quyền riêng tư.
앱에 대한 상세 정보는 준비 중입니다.|Thông tin chi tiết về ứng dụng sẽ được bổ sung.
버그 신고 양식은 준비 중입니다.|Biểu mẫu báo cáo sự cố sẽ sớm có.
제목|Chủ đề
상세 내용|Chi tiết
추후 입력 가능|Chưa khả dụng
제출 (준비 중)|Gửi (sắp có)
내용을 준비 중입니다.\n추후 업데이트될 예정이에요.|Nội dung sẽ sớm được bổ sung.
수면 데이터를 불러오지 못했습니다. 다시 시도해 주세요.|Không tải được dữ liệu giấc ngủ. Hãy thử lại.
(충분한 데이터가 모이지 않았습니다.)|(Chưa đủ dữ liệu.)
시작하기|Bắt đầu
스마트링을 연결하고\n묵주기도와 건강 관리를 시작하세요|Kết nối nhẫn để bắt đầu theo dõi sức khỏe và lần chuỗi Mân Côi.
설정 탭에서 기기를 연결할 수 있습니다.|Bạn có thể kết nối nhẫn trong Cài đặt.
앱으로 이동|Mở ứng dụng
묵주와 건강을 함께하는 스마트링|Nhẫn thông minh đồng hành khi lần chuỗi Mân Côi và theo dõi sức khỏe.
월요일|Thứ Hai
화요일|Thứ Ba
수요일|Thứ Tư
목요일|Thứ Năm
금요일|Thứ Sáu
토요일|Thứ Bảy
일요일|Chủ Nhật
월|T2
화|T3
수|T4
목|T5
금|T6
토|T7
일|CN
환희의 신비|Các mầu nhiệm Mùa Vui
고통의 신비|Các mầu nhiệm Mùa Thương
영광의 신비|Các mầu nhiệm Mùa Mừng
빛의 신비|Các mầu nhiệm Mùa Sáng
기쁨과 감사의 묵상|Suy niệm về niềm vui và lòng biết ơn
사랑과 헌신의 묵상|Suy niệm về tình yêu và sự dấn thân
부활과 희망의 묵상|Suy niệm về sự Phục Sinh và niềm hy vọng
공개와 소명의 묵상|Suy niệm về sứ vụ của Đức Kitô và ơn gọi
천사의 전언|Thiên thần truyền tin cho Đức Mẹ
엘리사벳 방문|Đức Mẹ thăm bà Êlisabét
예수님의 탄생|Chúa Giêsu giáng sinh
성전 봉헌|Dâng Chúa Giêsu trong Đền Thánh
성전에서 찾으신 예수님|Tìm thấy Chúa Giêsu trong Đền Thánh
겟세마니의 기도|Chúa Giêsu cầu nguyện trong vườn Ghếtsêmani
채찍에 맞으심|Chúa Giêsu chịu đánh đòn
가시관 쓰심|Chúa Giêsu chịu đội mão gai
십자가를 지심|Chúa Giêsu vác thập giá
십자가상에서 돌아가심|Chúa Giêsu chịu đóng đinh và chết trên thập giá
부활|Chúa Giêsu phục sinh
승천|Chúa Giêsu lên trời
성령 강림|Chúa Thánh Thần hiện xuống
성모 승천|Đức Mẹ được đưa lên trời
성모 대관|Đức Mẹ được đội triều thiên
세례|Chúa Giêsu chịu phép rửa
가나 혼잔|Tiệc cưới Cana
가나 혼인 잔치|Tiệc cưới Cana
하느님 나라 선포|Chúa Giêsu loan báo Nước Thiên Chúa
거룩한 변모|Chúa Giêsu hiển dung
마지막 만찬|Tiệc Ly
성모 마리아께서 하느님의 뜻을 겸손히 받아들이신 순간을 묵상합니다. 오늘도 주님의 초대에 “fiat(그렇게 하시옵소서)”로 응해 봅시다.|Hãy suy niệm về cách Đức Mẹ khiêm nhường đón nhận thánh ý Thiên Chúa. Hôm nay, ta có thể đáp lại lời mời gọi của Chúa ra sao?
“내 영혼이 주님을 찬송하며, 내 마음이 내 구주 안에서 기뻐 떨치네.” 이웃을 찾아가는 사랑과 기쁨을 나누는 마음을 기릅니다.|Đức Mẹ vui mừng vì Thiên Chúa là Đấng cứu độ. Hôm nay, hãy chia sẻ niềm vui ấy bằng cách quan tâm và đến với một người bên cạnh.
겸손한 구유에서 태어나신 주님. 고요한 밤, 목자들에게 전해진 기쁜 소식처럼 오늘 하루에도 평화를 전하는 사람이 되어 봅시다.|Chúa sinh ra trong máng cỏ đơn sơ. Nhớ đến các mục đồng đã đón tin vui, ta hãy mang bình an đến cho những người mình gặp hôm nay.
시므온과 안나의 눈으로 주님을 바라보듯, 일상 속 작은 순간에서도 하느님의 임재를 발견해 봅시다.|Ông Simêon và bà Anna đã nhận ra Chúa. Ta cũng có thể nhận ra sự hiện diện của Thiên Chúa trong những khoảnh khắc nhỏ của đời thường.
“왜 저를 찾으셨나요?” — 아버지 일을 하는 예수님. 우리도 오늘 하루를 하느님 뜻 안에서 살아가기를 구합니다.|Chúa Giêsu hướng về công việc của Chúa Cha. Hãy xin ơn để sống theo thánh ý Thiên Chúa trong ngày hôm nay.
“내 마음은 슬픔에 죽게 되었으니, 깨어 있어 함께 기도합시다.” 고통 앞에서도 하느님과 동행하는 기도의 힘을 묵상합니다.|Trong cơn buồn sầu, Chúa Giêsu muốn các môn đệ thức và cầu nguyện với Người. Hãy suy niệm về việc cầu nguyện giúp ta gần Chúa giữa lúc đau khổ.
고통을 받으시며도 사랑을 포기하지 않으신 주님. 오늘 겪는 작은 고난도 사랑 안에 봉헌해 봅시다.|Ngay cả khi chịu đau khổ, Chúa Giêsu vẫn yêu thương. Ta hãy dâng lên Người những thử thách nhỏ của hôm nay với lòng mến.
조롱과 고통 속에서도 참으신 주님. 우리도 받은 상처를 치유하며, 타인을 판단하지 않는 마음을 구합니다.|Chúa Giêsu chịu nhạo báng và đau đớn. Xin cho những vết thương của ta được chữa lành và cho ta biết gặp gỡ người khác mà không xét đoán.
우리 죄를 대신 짊어지신 사랑. 오늘의 짐을 주님께 맡기고, 이웃의 짐을 함께 나누어 봅시다.|Vì yêu thương, Chúa Giêsu mang lấy gánh nặng tội lỗi của chúng ta. Hãy phó thác gánh nặng của mình cho Người và chung tay đỡ gánh cho người bên cạnh.
“다 이루어졌다.” — 완성된 사랑. 하루의 끝, 모든 것을 하느님께 맡기는 신뢰를 기릅니다.|Trên thập giá, Chúa Giêsu yêu thương đến cùng. Khi ngày qua đi, ta hãy tập phó thác mọi sự cho Thiên Chúa.
무덤이 비어 있음 — 죽음을 이기신 주님. 오늘도 절망 너머의 희망을 품고 살아갑니다.|Ngôi mộ trống nhắc ta rằng Chúa đã chiến thắng sự chết. Hôm nay, xin cho ta giữ được niềm hy vọng ngay cả khi chán nản.
“내가 세상 끝날까지 너희와 함께 있겠다.” 혼자가 아님을 기억하며 하루를 시작합니다.|Chúa Giêsu hứa sẽ ở cùng chúng ta. Hãy bắt đầu ngày mới với niềm xác tín rằng ta không đơn độc.
불과 같은 성령, 담대한 증거. 오늘 필요한 용기와 지혜를 성령께 구합니다.|Chúa Thánh Thần đến như lửa, ban cho các môn đệ lòng can đảm để làm chứng. Hôm nay, hãy xin Người ban lòng can đảm và sự khôn ngoan ta cần.
찬미와 감사로 하느님을 높이신 성모님. 작은 일상 속에서도 감사의 기도를 이어갑니다.|Đức Mẹ ca ngợi và tạ ơn Thiên Chúa. Giữa những việc thường ngày, ta hãy dành một khoảnh khắc để dâng lời tạ ơn.
모든 성도의 어머니 되신 성모님. 오늘 하루, 성모님의 중보 아래 우리 가족과 이웃을 봉헌합니다.|Đức Mẹ là mẹ của mọi tín hữu. Hôm nay, ta hãy xin Mẹ chuyển cầu cho gia đình và những người sống quanh mình.
“이는 내 사랑하는 아들.” — 하느님의 사랑 안에서 우리 정체성을 묵상합니다.|Khi chịu phép rửa, Chúa Giêsu được tỏ cho ta biết là Người Con yêu dấu. Hãy nhìn lại chính mình dưới ánh sáng tình yêu Thiên Chúa.
필요한 이들의 간구에 응하신 주님. 오늘도 이웃의 필요에 관심을 기울여 봅시다.|Tại Cana, Chúa Giêsu đáp lại nhu cầu của những người đang cần giúp đỡ. Hôm nay, ta hãy để ý đến điều người bên cạnh đang cần.
“회개하고 복음을 믿으라.” 하루를 새로 시작하는 회개와 소망을 품습니다.|Chúa Giêsu mời ta hoán cải và tin vào Tin Mừng. Hãy đón nhận sự đổi mới và niềm hy vọng giúp ta bắt đầu lại.
빛 가운데 드러나신 주님의 영광. 어두운 순간에도 빛을 잃지 않도록 믿음을 구합니다.|Chúa tỏ vinh quang của Người trong ánh sáng. Hãy xin đức tin để không lạc mất ánh sáng ấy trong những lúc tối tăm.
사랑의 성찬, 우리와 함께 하시는 주님. 나눔과 섬김으로 그 사랑을 이어갑니다.|Trong Bí tích Thánh Thể, Chúa ở lại với chúng ta vì yêu thương. Hãy đem tình yêu ấy vào cuộc sống qua việc chia sẻ và phục vụ.
평균 심박수|Nhịp tim trung bình
수면 중 심박수|Nhịp tim khi ngủ
안정 시 심박수|Nhịp tim lúc nghỉ
평균 걸음수|Số bước trung bình
목표 대비|Tiến độ so với mục tiêu
하루 간|Trung bình theo ngày
변동폭|Mức dao động
총 수면 시간|Tổng thời gian ngủ
깸 횟수|Số lần thức giấc
취침 규칙성|Độ đều đặn của giờ đi ngủ
아직 데이터가 조금 더 모여야\n심박 메시지를 드릴 수 있어요.|Cần thêm dữ liệu để hiển thị xu hướng nhịp tim.
산소포화도가 미세하게 떨어진 상태예요.|Các chỉ số oxy trong máu thấp hơn mức thường lệ một chút.
수면 중 상태를 한 번 점검해보는 게 좋겠어요.|Thử xem các kết quả đo khi ngủ.
호흡과 산소 공급이 건강한 범위예요.|Các chỉ số oxy trong máu nằm trong khoảng thường thấy của bạn.
지금의 생활 패턴을 잘 유지해보세요.|Duy trì nếp sinh hoạt thường ngày.
산소포화도 변동폭이 큰 편입니다.|Các chỉ số oxy trong máu dao động nhiều hơn mức thường lệ.
안정이 필요할 수 있어요.|Bạn có thể nghỉ một lát.
호흡 리듬이 안정적으로 유지되고 있습니다.|Các chỉ số của bạn khá ổn định.
호흡 리듬이 대체로 안정적입니다.|Hầu hết các chỉ số của bạn khá ổn định.
요즘 심박수가 평소보다 살짝 높게 나왔어요.|Gần đây nhịp tim đo được cao hơn mức thường lệ một chút.
몸이 조금 피곤한 건 아닌지, 오늘은 천천히 쉬어볼까요?|Nếu thấy mệt, hôm nay bạn có thể giảm nhịp sinh hoạt một chút.
평균 심박수가 무난하게 유지되고 있어요.|Nhịp tim trung bình của bạn khá ổn định.
지금 페이스 그대로 가도 좋아요.|Duy trì nhịp sinh hoạt quen thuộc.
쉬고 있을 때 심박수가 평소보다 조금 높아요.|Nhịp tim lúc nghỉ cao hơn mức thường lệ một chút.
잠깐 숨 고르고 쉬는 시간을 가져보면 좋겠어요.|Hãy dành một chút thời gian để hít thở và nghỉ ngơi.
안정 시 심박수가 평소처럼 잘 유지되고 있어요.|Nhịp tim lúc nghỉ gần với mức thường lệ.
몸이 차분한 상태예요.|Các kết quả đo của bạn khá ổn định.
어젯밤 수면 중 심박 패턴이 평소랑 조금 달랐어요.|Nhịp tim khi ngủ đêm qua hơi khác mức thường lệ.
오늘은 무리하지 말고, 몸 신호를 잘 들어봐 주세요.|Hôm nay, hãy sinh hoạt nhẹ nhàng và để ý cơ thể cảm thấy thế nào.
자는 동안 심박수가 잘 내려갔어요.|Nhịp tim giảm trong lúc bạn ngủ.
몸이 충분히 쉬었다는 신호예요.|Điều này có thể liên quan đến thời gian nghỉ ngơi.
평소보다 활동량이 크게 적은 날이에요. (-30% 이하)|Mức vận động hôm nay thấp hơn thường lệ ít nhất 30%.
오늘 활동량이 평소보다 줄었어요. (-10% ~ -30%)|Mức vận động hôm nay thấp hơn thường lệ 10–30%.
평소와 비슷한 활동량이에요. (±10% 이내)|Mức vận động gần với thường lệ, chênh lệch trong khoảng 10%.
평소보다 많이 움직였어요!\n활동량이 증가했습니다. (+10% 이상)|Hôm nay bạn vận động nhiều hơn thường lệ ít nhất 10%.
달성률이 낮습니다.\n컨디션이 좋지 않았을 수 있어요. (60% 미만)|Hôm nay bạn đạt chưa đến 60% mục tiêu vận động.
오늘 활동 목표를 달성했어요! (100% 이상)\n수고 많았어요.|Bạn đã đạt mục tiêu vận động hôm nay. Làm tốt lắm!
평소보다 수면시간이 줄었어요.|Bạn ngủ ít hơn thường lệ.
컨디션에 영향을 줄 수 있습니다.|Hôm nay bạn có thể nhận thấy cơ thể hơi khác thường.
총수면시간이 충분해요.|Thời gian ngủ ghi nhận khá dài.
오늘 컨디션이 좋을 가능성이 높아요.|Hôm nay bạn có thể cảm thấy được nghỉ ngơi nhiều hơn.
총수면시간이 평소와 비슷해요.|Bạn ngủ gần bằng thời lượng thường lệ.
밤에 깨는 횟수가 늘었어요.|Bạn thức giấc nhiều lần hơn thường lệ.
수면 안정성이 떨어진 신호입니다.|Giấc ngủ có thể bị gián đoạn nhiều hơn.
평소보다 뒤척임이 조금 많았어요.|Bạn trở mình nhiều hơn thường lệ một chút.
밤 동안 거의 깨지 않으셨어요.|Ban đêm bạn ít thức giấc.
깊고 안정적인 수면이었어요.|Có một khoảng thời gian dài được ghi nhận là ngủ sâu.
취침 시간이 불규칙해지고 있어요.|Giờ đi ngủ của bạn đang kém đều đặn hơn.
취침 패턴이 잘 유지되고 있어요.|Giờ đi ngủ của bạn vẫn khá đều đặn.
야간 HRV|Biến thiên nhịp tim (HRV) ban đêm
메시지를 불러오고 있어요...|Đang tải nhận xét…
메시지를 불러오지 못했어요.|Không tải được nhận xét của bạn.
잠시 후 다시 확인해 주세요.|Hãy kiểm tra lại sau ít phút.
조금 더 모이면 알려드릴게요.|Khi có đủ dữ liệu, ứng dụng sẽ hiển thị thêm nhận xét.
(알 수 없음)|(Không xác định)
홈|Trang chủ
요약|Tổng quan
건강 상태|Tình trạng sức khỏe
상태|Trạng thái
알림|Thông báo
알림이 없습니다.|Không có thông báo.
미확인 알림|Thông báo chưa đọc
건|mục
기관 연결|Kết nối chăm sóc
보호자/기관 연결|Người chăm sóc và dịch vụ hỗ trợ
담당 생활지원사와 보호자 연결 정보를 표시합니다.|Xem thông tin liên hệ của người phụ trách hỗ trợ và người chăm sóc.
기기 상태|Trạng thái thiết bị
반지 상태|Trạng thái nhẫn
배터리, 연결 상태, 펌웨어 버전을 표시합니다.|Kiểm tra pin, kết nối và phiên bản firmware.
컨디션 점검|Kiểm tra xem bạn cảm thấy thế nào
재연결 중|Đang kết nối lại
연결 확인|Kiểm tra kết nối
트렌드|Xu hướng
긴급 연락|Liên hệ khẩn cấp
묵주기도 화면에서 손가락을 두드리며 기도하시면, 오늘의 묵상을 마음에 새기는 시간이 됩니다.|Khi lần chuỗi Mân Côi, hãy chạm để đếm và dành một chút thời gian suy niệm mầu nhiệm hôm nay.
오늘의 심박 메시지|Nhận xét về nhịp tim hôm nay
오늘의 건강 메세지|Nhận xét về sức khỏe hôm nay
평균 총 수면시간|Tổng thời gian ngủ trung bình
평균 깸 시간|Thời gian thức trung bình
평균 얕은수면시간|Thời gian ngủ nông trung bình
평균 렘수면 시간|Thời gian ngủ REM trung bình
평균 깊은수면시간|Thời gian ngủ sâu trung bình
유효한 측정값을 받지 못했습니다.|Không nhận được kết quả đo hợp lệ.
지원하지 않는 측정입니다.|Phép đo này không được hỗ trợ.
어젯밤 회복 데이터가 아직 없어요.\n수면 후 다시 확인보면 좋아요.|Chưa có dữ liệu phục hồi của đêm qua. Kiểm tra lại sau khi ngủ.
지난 2주 평균과 비교할 HRV 데이터가 아직 없어요.|Chưa đủ dữ liệu HRV để so sánh với mức trung bình hai tuần qua.
최근 2주 평균보다 회복 여력이 조금 떨어졌어요.|Chỉ số phục hồi thấp hơn một chút so với mức trung bình hai tuần qua.
잠깐 쉬어가도 괜찮아요.|Bạn có thể nghỉ một lát.
스트레스 반응이 무난하게 조절되고 있어요.|Xu hướng căng thẳng của bạn khá ổn định.
지금 리듬 그대로 가도 좋아요.|Duy trì nhịp sinh hoạt quen thuộc.
휴식이 잘 받아들여지고 있어요.|Việc nghỉ ngơi có vẻ đang có ích.
회복력이 올라가는 중이에요.|Chỉ số phục hồi đang tăng.
어젯밤 회복이 평소보다 낮았어요.|Chỉ số phục hồi đêm qua thấp hơn mức thường lệ.
오늘은 가볍게 움직이는 게 좋아요.|Hôm nay, bạn có thể vận động nhẹ nhàng.
회복 지표가 며칠째 내려가고 있어요.|Chỉ số phục hồi đã giảm trong vài ngày.
수면·휴식 패턴을 한번 점검해볼까요?|Hãy thử xem lại thói quen ngủ và nghỉ ngơi.
어제보다 회복 지표가 조금 낮아졌어요.|Chỉ số phục hồi thấp hơn hôm qua một chút.
오늘은 무리하지 않는 게 좋겠어요.|Hôm nay, hãy cân nhắc sinh hoạt nhẹ nhàng hơn.
회복 신호가 좋아 보여요.|Chỉ số phục hồi có dấu hiệu cải thiện.
오늘 컨디션을 기대해도 괜찮아요.|Hôm nay bạn có thể cảm thấy được nghỉ ngơi nhiều hơn.
어젯밤 회복이 평소랑 비슷해요.|Chỉ số phục hồi đêm qua gần với mức thường lệ.
지금 생활 패턴을 유지해보세요.|Duy trì nếp sinh hoạt thường ngày.
이번 주|Tuần này
이번 달|Tháng này
최근 3개월|Ba tháng gần đây
평소보다 낮은 편이라 몸이 편안했을 수 있어요.|Chỉ số thấp hơn thường lệ, có thể liên quan đến lúc nghỉ ngơi.
무난하게 유지되고 있어요.|Các kết quả đo khá ổn định.
조금 활발한 편이에요. 충분히 쉬어주세요.|Chỉ số cao hơn một chút. Hãy dành thời gian nghỉ ngơi.
평소보다 높은 편이라 오늘은 천천히 쉬어볼까요?|Chỉ số cao hơn thường lệ. Hôm nay, bạn có thể giảm nhịp sinh hoạt một chút.
휴식이 잘 된 순간이에요.|Có thể đây là khoảng thời gian bạn đang nghỉ.
몸이 차분해진 구간이 있었어요.|Có một khoảng thời gian chỉ số thấp hơn.
활동이나 긴장이 있었을 수 있어요.|Có thể liên quan đến vận động hoặc căng thẳng.
가벼운 운동이나 스트레스 때 흔히 나오는 수준이에요.|Chỉ số này có thể xuất hiện khi vận động nhẹ hoặc lúc căng thẳng.
크게 벗어나지 않은 범위예요.|Kết quả đo gần với khoảng thường lệ.
조금만 더 움직여볼까요?|Vận động thêm một chút để tiến gần hơn đến mục tiêu.
아주 활발하게 움직인 하루였어요.|Hôm nay bạn đã vận động nhiều.
미사 · 말씀|Thánh lễ và Lời Chúa
확인|Xác nhận
동의|Tôi đồng ý
수락|Chấp nhận
이전 날|Ngày trước
다음 날|Ngày sau
''';

const viPatterns = r'''
{1}: average {2} bpm|{1}: trung bình {2} nhịp/phút
{1}: lowest {2} bpm|{1}: thấp nhất {2} nhịp/phút
{1}: highest {2} bpm|{1}: cao nhất {2} nhịp/phút
{1}: no heart rate data yet.|{1}: Chưa có dữ liệu nhịp tim.
You reached about {1}% of your goal today.|Hôm nay bạn đã đạt khoảng {1}% mục tiêu.
You reached about {1}% of your goal today!|Hôm nay bạn đã đạt khoảng {1}% mục tiêu!
Couldn’t open email. Write to {1} directly.|Không mở được ứng dụng email. Hãy gửi thư trực tiếp đến {1}.
{1}:00|{1}:00
Goal: {1} steps|Mục tiêu: {1} bước
Couldn’t disconnect the ring.|Không thể ngắt kết nối nhẫn.
Couldn’t load the data.|Không tải được dữ liệu.
Automatic interval: {1} min|Tự động đo mỗi {1} phút
{1} min|{1} phút
{1} min ago|{1} phút trước
{1} h ago|{1} giờ trước
{1} h {2} min ago|{1} giờ {2} phút trước
Yesterday|Hôm qua
{1} days ago|{1} ngày trước
{1} h {2} min|{1} giờ {2} phút
Average: {1} h {2} min|Trung bình: {1} giờ {2} phút
Bedtime {1} · Wake-up {2}|Ngủ lúc {1} · Thức dậy lúc {2}
Charging · {1}|Đang sạc · {1}
Reconnecting to {1}…|Đang kết nối lại với {1}…
Connected to {1}|Đã kết nối với {1}
{1}\nPlease wait a moment.|{1}\nVui lòng chờ trong giây lát.
Heart rate: {1}|Nhịp tim: {1}
Blood oxygen: {1}|Độ bão hòa oxy: {1}
Ring-estimated stress score: {1} pts|Điểm căng thẳng do nhẫn ước tính: {1} điểm
Version {1} ({2})|Phiên bản {1} ({2})
1 decade|1 chục kinh
{1} decades|{1} chục kinh
Offer your {1} for World Youth Day Seoul 2027?|Bạn có muốn dâng {1} cho Ngày Giới trẻ Thế giới Seoul 2027 không?
Your offering of {1} was sent. Thank you.|Đã gửi lời dâng {1}. Xin cảm ơn.
Five reflections: {1}|Năm bài suy niệm: {1}
Focus on reflection {1} today.|Hôm nay, hãy tập trung vào bài suy niệm số {1}.
''';
