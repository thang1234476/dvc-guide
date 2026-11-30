from copy import deepcopy
import pytest
from app.services.source_answers import identity_view,source_answer,workflow_fallback


def test_identity_keeps_complete_exceptions_and_source_unchanged(procedures,runtime):
    proc=deepcopy(procedures['1.000894']);before=deepcopy(proc)
    question='Đăng ký kết hôn cần xuất trình giấy tờ tùy thân nào?'
    view,indices=identity_view(question,proc)
    assert indices==[0,1,2,3]
    assert view['ho_so']==proc['ho_so'][:4]
    assert proc==before
    answer=source_answer(question,proc,runtime.core)
    assert answer.flow=='source_identity'
    assert 'không khai thác được' in answer.answer and 'không phải tải lên' in answer.answer
    assert 'Tờ khai đăng ký kết hôn theo mẫu' not in answer.answer
    assert 'còn giá trị sử dụng' in answer.answer


def test_identity_does_not_drop_another_requested_document_group(procedures):
    proc=procedures['1.000894']
    view,indices=identity_view('Giấy tờ tùy thân và giấy tờ cư trú cần những gì?',proc)
    assert not indices and view is proc


def test_mixed_topic_not_return_partial_identity_only(procedures,runtime):
    assert source_answer('Cần giấy tờ tùy thân nào và lệ phí bao nhiêu?',procedures['1.000894'],runtime.core) is None


def test_receipt_docs_are_not_the_submission_dossier(procedures,runtime):
    q='Chồng tôi bị rách thẻ thường trú. Khi đến nhận lại thẻ mới cần mang giấy tờ gì để đối chiếu?'
    answer=source_answer(q,procedures['2.000460'],runtime.core)
    assert answer.flow=='source_receipt'
    assert 'giấy hẹn trả kết quả' in answer.answer and 'biên lai thu tiền' in answer.answer
    assert 'NA13' not in answer.answer and '02 ảnh' not in answer.answer


def test_deadline_retains_working_days_verification_and_conflict_notice(procedures,runtime):
    proc=deepcopy(procedures['2.000540']);before=deepcopy(proc)
    q='Thời gian giải quyết đăng ký lại nuôi con nuôi là bao nhiêu ngày làm việc?'
    answer=source_answer(q,proc,runtime.core)
    assert answer.flow=='source_deadline'
    assert '05 ngày làm việc' in answer.answer and '10 ngày làm việc' in answer.answer
    assert 'trường hợp phải xác minh' in answer.answer
    assert answer.warnings and 'chưa nhất quán' in answer.answer
    assert proc==before
    proc['cach_thuc'][0]['thoi_han']['don_vi']='ngay_lam_viec'
    assert not source_answer(q,proc,runtime.core).warnings


def test_unknown_unit_not_converted_to_total_working_days(procedures,runtime):
    assert source_answer('Tổng thời hạn giải quyết đăng ký kết hôn là bao nhiêu ngày làm việc?',procedures['1.000894'],runtime.core) is None


def test_online_submission_stops_before_staff_processing(procedures,runtime):
    q='Các bước nộp hồ sơ trực tuyến đăng ký khai sinh tại khu vực biên giới diễn ra như thế nào?'
    answer=source_answer(q,procedures['1.000110'],runtime.core)
    assert answer.flow=='source_online_submission'
    assert 'Cổng dịch vụ công quốc gia' in answer.answer and 'đính kèm' in answer.answer
    assert 'Miễn lệ phí cho' in answer.answer
    assert 'Cán bộ tiếp nhận' not in answer.answer
    assert 'thẩm tra hồ sơ' not in answer.answer


def test_workflow_missing_online_confirmation_falls_back_to_complete_source(procedures):
    proc=procedures['1.000894']
    answer=workflow_fallback('Tôi muốn đăng ký kết hôn thì như thế nào?',
        'Bạn nộp hồ sơ trực tiếp hoặc trực tuyến, sau đó nhận kết quả.\n\nNguồn: '+proc['ten'],proc)
    assert answer.flow=='source_workflow_fallback'
    assert 'xác nhận (tối đa một ngày)' in answer.answer
    assert 'hai bên nam, nữ phải có mặt' in answer.answer
    assert 'mỗi bên nam, nữ nhận 01 bản chính' in answer.answer
    assert workflow_fallback('Quy trình nộp trực tiếp thế nào?','Nộp trực tiếp.',proc) is None


def test_simple_fee_reads_current_values(procedures,runtime):
    proc=deepcopy(procedures['1.000894'])
    proc['cach_thuc']=[{'hinh_thuc':'truc_tiep','le_phi':[{'so_tien':137000,'tien_te':'VND','mien_phi':False}]}]
    q='Lệ phí trong bản ghi hiện tại là bao nhiêu?'
    assert '137000 VND' in source_answer(q,proc,runtime.core).answer
    proc['cach_thuc'][0]['le_phi'][0]['so_tien']=249000
    assert '249000 VND' in source_answer(q,proc,runtime.core).answer
    proc['cach_thuc'][0]['le_phi'][0]['ghi_chu']='Chỉ áp dụng với trường hợp A.'
    assert source_answer(q,proc,runtime.core) is None


def test_channel_specific_deadlines_do_not_use_general_excerpt(procedures,runtime):
    proc=deepcopy(procedures['2.000540'])
    assert source_answer('Thời hạn nộp trực tuyến là bao lâu?',proc,runtime.core) is None
    other=deepcopy(proc['cach_thuc'][0]);other['hinh_thuc']='truc_tuyen';other['thoi_han']['so']=7
    proc['cach_thuc'].append(other)
    assert source_answer('Thời hạn giải quyết là bao lâu?',proc,runtime.core) is None


def test_admin_time_edit_with_stale_narrative_is_explicitly_flagged(procedures,runtime):
    proc=deepcopy(procedures['2.000540'])
    proc['cach_thuc'][0]['thoi_han']={'so':7,'don_vi':'ngay_lam_viec'}
    answer=source_answer('Thời hạn giải quyết là bao lâu?',proc,runtime.core)
    assert answer.warnings and '7 ngày làm việc' in answer.answer and 'không khớp' in answer.answer


@pytest.mark.parametrize(('pid','question'),[
 ('1.000894','Giấy tờ tùy thân cần loại nào?'),
 ('2.000460','Khi nhận lại thẻ cần mang giấy tờ gì để đối chiếu?'),
 ('2.000540','Thời hạn giải quyết là bao nhiêu ngày làm việc?'),
 ('1.000110','Các bước nộp hồ sơ trực tuyến diễn ra như thế nào?'),
])
def test_source_answers_pass_frozen_guard_against_original_evidence(procedures,runtime,pid,question):
    answer=source_answer(question,procedures[pid],runtime.core)
    assert answer is not None
    messages=runtime.evidence_messages(question,[pid],procedures)
    ok,reason=runtime.verify(answer.answer,question,messages,[pid],procedures)
    assert ok,reason


def test_workflow_keywords_alone_do_not_prove_condition_coverage(procedures):
    proc = procedures['1.000894']
    raw = 'Nộp trực tuyến, kiểm tra biểu mẫu và xác nhận.\nNguồn: ' + proc['ten']
    answer = workflow_fallback('Quy trình như thế nào?', raw, proc)
    assert answer and 'xác nhận (tối đa một ngày)' in answer.answer


@pytest.mark.parametrize('question', [
    'Giấy tờ tùy thân và quy trình thực hiện như thế nào?',
    'Lệ phí và hình thức nộp của thủ tục này là gì?',
])
def test_mixed_intents_do_not_use_a_partial_source_shortcut(procedures, runtime, question):
    proc = deepcopy(procedures['1.000894'])
    proc['cach_thuc'] = [{'hinh_thuc':'truc_tiep','le_phi':[{'so_tien':137000,'tien_te':'VND','mien_phi':False}]}]
    assert source_answer(question, proc, runtime.core) is None


def test_full_workflow_request_does_not_accidentally_become_a_dossier_overview(procedures, runtime):
    assert source_answer('Hãy trình bày toàn bộ quy trình đăng ký kết hôn', procedures['1.000894'], runtime.core) is None


def test_workflow_keeps_presence_condition_even_if_confirmation_is_already_in_answer(procedures):
    proc = deepcopy(procedures['1.000894'])
    confirmation = [line.strip() for part in proc['trinh_tu'] for line in part.splitlines()
                    if 'xác nhận' in line.lower() and 'người yêu cầu' in line.lower()]
    raw = '\n'.join(confirmation)
    result = workflow_fallback('Quy trình đăng ký kết hôn như thế nào?', raw, proc)
    assert result is not None
    assert 'hai bên' in result.answer.lower()
