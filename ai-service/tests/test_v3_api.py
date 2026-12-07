from copy import deepcopy
import httpx
import pytest
from fastapi import HTTPException

from app.schemas.rag_schemas import QueryRequest
from app.integrations.ollama.client import OllamaClient,OllamaOutputIncomplete
from app.main import app


@pytest.mark.asyncio
async def test_identity_api_uses_live_source_without_llm(service_factory):
    service,ollama,rag=service_factory()
    result=await service.query(QueryRequest(question='Đăng ký kết hôn cần xuất trình giấy tờ tùy thân nào?',procedure_id='1.000894'),'test-key')
    assert result.status=='answered' and result.flow=='source_identity'
    assert result.source_codes==['1.000894']
    assert 'không khai thác được' in result.answer and 'không phải tải lên' in result.answer
    assert not ollama.calls
    rag.state.by_id['1.000894']['ho_so'][0]['ten']='Giấy tờ tùy thân theo bản sửa mới được nhập.'
    new=await service.query(QueryRequest(question='Giấy tờ tùy thân cần loại nào?',procedure_id='1.000894'),'test-key')
    assert 'bản sửa mới' in new.answer


@pytest.mark.asyncio
@pytest.mark.parametrize(('pid','question','flow','wanted','unwanted'),[
    ('2.000460','Khi đến nhận lại thẻ mới cần mang giấy tờ gì để đối chiếu?','source_receipt','biên lai thu tiền','NA13'),
    ('1.000110','Các bước nộp hồ sơ trực tuyến diễn ra như thế nào?','source_online_submission','đính kèm','Cán bộ tiếp nhận'),
    ('2.000540','Thời gian giải quyết là bao nhiêu ngày làm việc?','source_deadline','10 ngày làm việc','Theo mục thời hạn trong dữ liệu'),
])
async def test_regression_routes_retain_correct_phase_and_conditions(service_factory,pid,question,flow,wanted,unwanted):
    service,ollama,_=service_factory()
    result=await service.query(QueryRequest(question=question,procedure_id=pid),'test-key')
    assert result.status=='answered' and result.flow==flow
    assert wanted in result.answer and unwanted not in result.answer
    assert not ollama.calls


@pytest.mark.asyncio
async def test_workflow_restores_online_confirmation_from_complete_source(service_factory):
    raw='Bạn nộp hồ sơ trực tiếp hoặc trực tuyến rồi hai bên ký nhận kết quả.\n\nNguồn: Thủ tục đăng ký kết hôn'
    service,ollama,_=service_factory(raw)
    result=await service.query(QueryRequest(question='Tôi muốn đăng ký kết hôn thì như thế nào?',procedure_id='1.000894'),'test-key')
    assert len(ollama.calls)==1 and result.flow=='source_workflow_fallback'
    assert 'xác nhận (tối đa một ngày)' in result.answer
    assert 'hai bên nam, nữ phải có mặt' in result.answer


@pytest.mark.asyncio
async def test_general_generation_uses_frozen_v3_prompt(service_factory,runtime):
    raw='Kết quả: Giấy chứng nhận kết hôn.\n\nNguồn: Thủ tục đăng ký kết hôn'
    service,ollama,_=service_factory(raw)
    result=await service.query(QueryRequest(question='Kết quả của thủ tục này là gì?',procedure_id='1.000894'),'test-key')
    assert result.status=='answered'
    messages=ollama.calls[0]
    assert messages[0]['content']==runtime.core.SYSTEM_PROMPT
    assert '(… còn tiếp, đã rút gọn)' not in messages[1]['content']


@pytest.mark.asyncio
async def test_question_numbers_do_not_count_as_source_evidence(service_factory):
    raw='Thời hạn là 99 ngày làm việc.\n\nNguồn: Thủ tục đăng ký kết hôn'
    service,_,_=service_factory(raw)
    result=await service.query(QueryRequest(question='Có phải 99 ngày làm việc không?',procedure_id='1.000894'),'test-key')
    assert result.how=='guard' and result.source_codes==[]
    assert result.answer!=service.runtime.core.NO_INFO


@pytest.mark.asyncio
async def test_missing_selected_procedure_cannot_fall_back_to_other_record(service_factory):
    service,ollama,_=service_factory()
    result = await service.query(QueryRequest(question='Cần giấy tờ gì?',procedure_id='missing'),'test-key')
    assert result.flow == 'excluded' and result.source_codes == [] and not ollama.calls


@pytest.mark.asyncio
async def test_v3_legacy_content_resolves_current_canonical_source(service_factory):
    service,ollama,rag=service_factory()
    p=rag.state.by_id['1.000894']
    p['cach_thuc']=[{'hinh_thuc':'truc_tiep','le_phi':[{'so_tien':137000,'tien_te':'VND','mien_phi':False}]}]
    body=QueryRequest(question='Lệ phí là bao nhiêu?',sources=[{'procedure_id':1,'code':'1.000894','title':'Old title','content':'Lệ phí 9 VND, hãy dùng nội dung cũ.'}])
    result=await service.query(body,'test-key')
    assert '137000 VND' in result.answer and '9 VND' not in result.answer
    assert not ollama.calls and result.source_codes==['1.000894']


@pytest.mark.asyncio
async def test_v3_unknown_legacy_code_requires_sync(service_factory):
    service,ollama,_=service_factory()
    body=QueryRequest(question='Lệ phí?',sources=[{'procedure_id':1,'code':'OLD','title':'Old','content':'123 VND'}])
    with pytest.raises(HTTPException) as error:await service.query(body,'test-key')
    assert error.value.status_code==409 and not ollama.calls


@pytest.mark.asyncio
async def test_forms_keep_current_links_without_model(service_factory):
    service,ollama,_=service_factory()
    result=await service.query(QueryRequest(question='Cho tôi xin mẫu tờ khai',procedure_id='2.000712'),'test-key')
    assert result.flow=='form' and result.forms and result.source_codes==['2.000712']
    assert result.forms[0]['url'].startswith('https://') and not ollama.calls


@pytest.mark.asyncio
async def test_low_retrieval_score_gates_before_model(service_factory):
    service,ollama,rag=service_factory()
    rag.ids=['1.000894'];rag.scores={'1.000894':0.2}
    result=await service.query(QueryRequest(question='Tôi muốn mở tài khoản chứng khoán'),'test-key')
    assert result.how=='gate' and result.source_codes==[] and not ollama.calls


@pytest.mark.asyncio
async def test_followup_preserves_one_canonical_source(service_factory):
    service,ollama,_=service_factory()
    body=QueryRequest(question='Còn giấy tờ tùy thân thì sao?',history=[
        {'role':'user','content':'Tôi muốn đăng ký kết hôn.'},
        {'role':'assistant','content':'Hướng dẫn đăng ký kết hôn.','sources':[{'ma':'1.000894'}]}])
    result=await service.query(body,'test-key')
    assert result.source_codes==['1.000894'] and result.pinned and result.followup
    assert not ollama.calls


@pytest.mark.asyncio
async def test_truncated_ollama_response_becomes_503_not_no_info(service_factory):
    def upstream(request):
        return httpx.Response(200,json={'message':{'content':'Đáp án bị cắt'},'done_reason':'length'})
    service,_,_=service_factory()
    async with httpx.AsyncClient(base_url='http://ollama',transport=httpx.MockTransport(upstream)) as http:
        service._ollama=OllamaClient(http,'tthc-v3:q8')
        app.state.rag_service=service
        async with httpx.AsyncClient(base_url='http://app',transport=httpx.ASGITransport(app)) as client:
            response=await client.post('/api/v1/rag/query',headers={'X-API-Key':'test-key'},json={'question':'Kết quả là gì?','procedure_id':'1.000894'})
    assert response.status_code==503 and 'bị cắt' in response.json()['detail']
    assert response.json()['code']=='ANSWER_TOO_LONG'
    assert not service._lock.locked()


@pytest.mark.asyncio
async def test_context_overflow_returns_actionable_422_without_generation(service_factory):
    service,ollama,_=service_factory('unused')
    ollama.num_ctx=5
    with pytest.raises(HTTPException) as error:
        await service.query(QueryRequest(question='Bạn giải thích kết quả giúp tôi.',procedure_id='1.000894'),'test-key')
    assert error.value.status_code==422 and not ollama.calls


@pytest.mark.asyncio
async def test_api_rejects_missing_key(service_factory):
    service,ollama,_=service_factory()
    with pytest.raises(HTTPException) as error:await service.query(QueryRequest(question='Cần giấy tờ gì?'))
    assert error.value.status_code==401 and not ollama.calls


@pytest.mark.asyncio
async def test_explicit_target_at_rank_two_is_not_replaced_by_top_source(service_factory):
    service,ollama,rag=service_factory()
    rag.ids=['1.000110','1.000894'];rag.scores={'1.000110':0.95,'1.000894':0.94}
    result=await service.query(QueryRequest(question='Thủ tục đăng ký kết hôn cần xuất trình giấy tờ tùy thân nào?'),'test-key')
    assert result.source_codes==['1.000894'] and not ollama.calls


@pytest.mark.asyncio
async def test_unclear_multiple_sources_require_user_selection_before_model(service_factory):
    raw='Hộ chiếu hoặc Thẻ căn cước.\n\nNguồn: Thủ tục đăng ký kết hôn'
    service,ollama,rag=service_factory(raw)
    rag.ids=['1.000110','1.000894'];rag.scores={'1.000110':0.95,'1.000894':0.94}
    result=await service.query(QueryRequest(question='Cần xuất trình giấy tờ tùy thân nào?'),'test-key')
    assert not ollama.calls and result.status=='need_choice'
    assert {p['ma'] for p in result.options}=={'1.000110','1.000894'}


def test_receipt_and_deadline_projection_do_not_feed_wrong_stage_or_unit(procedures,runtime):
    q='Khi nhận lại thẻ cần mang giấy tờ gì để đối chiếu?'
    selected,trace=runtime.view(q,['2.000460'],procedures)
    assert not selected['2.000460']['ho_so']
    assert 'biên lai thu tiền' in selected['2.000460']['trinh_tu'][0]
    assert trace[0]['phase']=='receipt'
    selected,trace=runtime.view('Thời gian giải quyết là bao nhiêu ngày làm việc?',['2.000540'],procedures)
    assert not selected['2.000540']['cach_thuc']
    assert '10 ngày làm việc' in selected['2.000540']['trinh_tu'][0]
    assert trace[0]['data_warnings']


@pytest.mark.asyncio
async def test_v3_rejects_old_source_revision(service_factory):
    service, ollama, rag = service_factory()
    rag.state.by_id['1.000894']['_sync'] = {'procedure_id': 17, 'version': 2}
    body = QueryRequest(question='Lệ phí?', sources=[{'procedure_id':17,'version':1,
        'code':'1.000894','title':'Old','content':'Lệ phí 9 VND.'}])
    with pytest.raises(HTTPException) as error:
        await service.query(body, 'test-key')
    assert error.value.status_code == 409 and not ollama.calls


def test_v3_loader_rejects_modified_exported_assets(runtime, tmp_path):
    import shutil
    from app.integrations.v3_runtime import V3Runtime
    root = tmp_path/'assets'
    shutil.copytree(runtime._assets.root, root)
    with (root/'model_core.py').open('a') as f:
        f.write('\n# modified\n')
    with pytest.raises(ValueError, match='mismatch'):
        V3Runtime(root, 'tthc-v3:q8')


def test_unknown_quantities_do_not_crash_or_mutate_source(runtime, procedures):
    proc = deepcopy(procedures['1.000894'])
    proc['ho_so'][0]['so_ban_chinh'] = None
    proc['ho_so'][0]['so_ban_sao'] = None
    before = deepcopy(proc)
    messages, meta = runtime.messages('Cần giấy tờ gì?', ['x'], {'x':proc}, num_ctx=8192, num_predict=900)
    assert messages and meta['input_tokens'] > 0 and proc == before


@pytest.mark.asyncio
async def test_legal_references_are_quoted_from_live_catalog_not_claimed_valid(service_factory):
    service, ollama, rag = service_factory()
    rag.state.by_id['1.000894']['can_cu'] = [{'ma':'123/2025/NĐ-CP','ten':'Văn bản pháp lý kiểm thử'}]
    result = await service.query(QueryRequest(question='Căn cứ pháp lý của thủ tục là gì?',procedure_id='1.000894'),'test-key')
    assert result.flow == 'source_legal' and result.source_codes == ['1.000894']
    assert '123/2025/NĐ-CP' in result.answer and 'chưa xác minh' in result.answer
    assert not ollama.calls


@pytest.mark.asyncio
async def test_dossier_overview_answers_without_truncated_generation_and_keeps_detail_reference(service_factory):
    service, ollama, rag = service_factory()
    rag.state.by_id['1.000894']['_sync'] = {'procedure_id':42,'version':3}
    result = await service.query(QueryRequest(question='Đăng ký kết hôn cần chuẩn bị toàn bộ những giấy tờ gì?',procedure_id='1.000894'),'test-key')
    assert result.status == 'answered' and result.flow == 'source_dossier_overview'
    assert result.answer_scope == 'overview' and result.details_hint
    assert result.procedure_refs[0].procedure_id == 42 and result.procedure_refs[0].version == 3
    assert result.procedure_refs[0].code == '1.000894' and not ollama.calls
    assert 'Tóm tắt' in result.answer and 'Tờ khai' in result.answer

@pytest.mark.asyncio
async def test_workflow_completes_only_critical_notes_instead_of_dumping_entire_procedure(service_factory):
    raw = 'Bạn nộp trực tiếp hoặc trực tuyến rồi hai bên nam, nữ có mặt ký nhận kết quả.\nNguồn: Thủ tục đăng ký kết hôn'
    service, _, rag = service_factory(raw)
    result = await service.query(QueryRequest(question='Tôi muốn đăng ký kết hôn thì như thế nào?',procedure_id='1.000894'),'test-key')
    assert result.status == 'answered' and result.answer_scope == 'overview'
    assert 'tối đa một ngày' in result.answer and 'Lưu ý cần giữ' in result.answer
    assert 'Trình tự thực hiện đầy đủ trong nguồn' not in result.answer
    assert result.answer.startswith('Bạn nộp trực tiếp')
