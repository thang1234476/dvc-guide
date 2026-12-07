from copy import deepcopy
import pytest
from app.schemas.rag_schemas import QueryRequest, SourceVersion
from app.services.routing import exact_targets


@pytest.mark.asyncio
async def test_real_failed_question_routes_without_retrieval_or_generation(service_factory):
    service, llm, rag = service_factory()
    def fail(*args, **kwargs): raise AssertionError('Unexpected dense/reranker call')
    rag.search = fail
    answer = await service.query(QueryRequest(question='tôi muốn đăng ký kết hôn thì cần những gì?'), 'test-key')
    assert answer.flow == 'source_dossier_overview' and answer.source_codes == ['1.000894']
    assert answer.answer_scope == 'overview' and not llm.calls
    assert 'Tờ khai' in answer.answer and answer.details_hint


@pytest.mark.asyncio
async def test_explicit_code_uses_current_scoped_catalog(service_factory):
    service, llm, rag = service_factory()
    answer = await service.query(QueryRequest(question='1.000894 cần những giấy tờ gì?'), 'test-key')
    assert answer.source_codes == ['1.000894'] and not llm.calls
    del rag.state.by_id['1.000894']
    answer = await service.query(QueryRequest(question='1.000894 cần những giấy tờ gì?'), 'test-key')
    assert answer.source_codes == [] and answer.status == 'no_info'


def test_generic_title_does_not_override_foreign_qualifier(procedures):
    records = deepcopy(procedures)
    foreign = deepcopy(records['1.000894']); foreign['ten'] = 'Đăng ký kết hôn có yếu tố nước ngoài'
    records['FOREIGN'] = foreign
    assert exact_targets('Đăng ký kết hôn với người nước ngoài cần giấy tờ gì?', records) == []
    assert exact_targets('Đăng ký kết hôn có yếu tố nước ngoài cần giấy tờ gì?', records) == ['FOREIGN']
    assert exact_targets('So sánh đăng ký kết hôn và đăng ký lại kết hôn', records) == []
    # This safeguard must also hold without a lexically-related foreign title.
    assert exact_targets('Đăng ký kết hôn với người nước ngoài cần gì?', procedures) == []


@pytest.mark.asyncio
async def test_form_search_must_pass_relevance_gate(service_factory):
    service, llm, rag = service_factory()
    rag.ids = ['1.000894']; rag.scores = {'1.000894': .2}
    answer = await service.query(QueryRequest(question='Cho tôi xin mẫu đăng ký tài khoản chứng khoán'), 'test-key')
    assert answer.status == 'need_choice' and not answer.forms and not answer.source_codes
    assert not llm.calls


@pytest.mark.asyncio
async def test_clear_retrieval_sends_only_primary_record_to_model(service_factory):
    service, llm, rag = service_factory('Kết quả: Giấy chứng nhận kết hôn.\n\nNguồn: Thủ tục đăng ký kết hôn')
    rag.ids = ['1.000894', '1.000110']; rag.scores = {'1.000894': .99, '1.000110': .88}
    answer = await service.query(QueryRequest(question='Kết quả là gì?'), 'test-key')
    assert answer.status == 'answered' and answer.source_codes == ['1.000894']
    assert 'Thủ tục đăng ký khai sinh tại khu vực biên giới' not in llm.calls[0][-1]['content']
    assert llm.options[0]['num_ctx'] >= service._trace['prompt_meta']['input_tokens'] + llm.num_predict + 128
    assert llm.options[0]['num_ctx'] < 8192


@pytest.mark.asyncio
async def test_context_capacity_grows_for_larger_complete_source(service_factory):
    service, llm, rag = service_factory('Giấy chứng nhận kết hôn.\nNguồn: Thủ tục đăng ký kết hôn')
    rag.state.by_id['1.000894']['ket_qua'] = [{'ten': 'Giấy chứng nhận kết hôn. ' + 'Thông tin kết quả theo nguồn. ' * 400}]
    await service.query(QueryRequest(question='Kết quả của thủ tục là gì?', procedure_id='1.000894'), 'test-key')
    needed = service._trace['prompt_meta']['input_tokens'] + llm.num_predict + 128
    assert 2048 < llm.options[0]['num_ctx'] <= 8192 and llm.options[0]['num_ctx'] >= needed
    assert llm.calls[0][-1]['content'].count('Thông tin kết quả theo nguồn.') == 400


@pytest.mark.asyncio
async def test_comparison_keeps_both_sources_and_reserves_output_budget(service_factory):
    service, llm, rag = service_factory('Chưa xác minh.\nNguồn: Thủ tục đăng ký kết hôn')
    rag.ids = ['1.000894', '1.000110']; rag.scores = {'1.000894': .99, '1.000110': .98}
    await service.query(QueryRequest(question='So sánh hai thủ tục này: mỗi thủ tục được cấp gì?'), 'test-key')
    assert '1.000894' in llm.calls[0][-1]['content'] and '1.000110' in llm.calls[0][-1]['content']
    assert llm.options[0]['num_ctx'] >= service._trace['prompt_meta']['input_tokens'] + llm.num_predict + 128


@pytest.mark.asyncio
async def test_ambiguous_retrieval_asks_before_generation(service_factory):
    service, llm, rag = service_factory()
    rag.ids = ['1.000110', '1.000894']; rag.scores = {'1.000110': .95, '1.000894': .94}
    answer = await service.query(QueryRequest(question='Tôi cần xuất trình giấy tờ gì?'), 'test-key')
    assert answer.status == 'need_choice' and len(answer.options) == 2
    assert not answer.source_codes and not llm.calls


@pytest.mark.asyncio
async def test_duplicate_titles_need_selection_without_reranking(service_factory, procedures):
    records = deepcopy(procedures); records['DUPLICATE'] = deepcopy(records['1.000894'])
    service, llm, rag = service_factory(records=records)
    def fail(*args, **kwargs): raise AssertionError('Unexpected dense/reranker call')
    rag.search = fail
    answer = await service.query(QueryRequest(question='Đăng ký kết hôn cần giấy tờ gì?'), 'test-key')
    assert answer.status == 'need_choice' and {o['ma'] for o in answer.options} == {'1.000894', 'DUPLICATE'}
    assert not llm.calls


@pytest.mark.asyncio
async def test_conflicting_explicit_code_and_title_require_user_choice(service_factory, procedures):
    service, llm, _ = service_factory()
    other = procedures['1.000110']['ten']
    answer = await service.query(QueryRequest(question=f'Mã 1.000894: {other} cần giấy tờ gì?'), 'test-key')
    assert answer.status == 'need_choice' and {o['ma'] for o in answer.options} == {'1.000110', '1.000894'}
    assert not llm.calls


@pytest.mark.asyncio
async def test_pure_conditions_preserve_complete_source(service_factory):
    service, llm, rag = service_factory()
    rag.state.by_id['1.000894']['yeu_cau_dieu_kien'] = 'Nam từ đủ 20 tuổi; nữ từ đủ 18 tuổi. Không thuộc trường hợp cấm kết hôn.'
    answer = await service.query(QueryRequest(question='Điều kiện đăng ký kết hôn'), 'test-key')
    assert answer.flow == 'source_conditions' and 'Không thuộc trường hợp cấm' in answer.answer
    assert not llm.calls


def test_result_projection_does_not_drop_another_requested_topic(runtime, procedures):
    before = deepcopy(procedures['1.000894'])
    selected, trace = runtime.view('Kết quả của thủ tục là gì?', ['1.000894'], procedures)
    assert selected['1.000894']['ket_qua'] == before['ket_qua']
    assert not selected['1.000894']['ho_so'] and trace[0]['phase'] == 'result'
    assert procedures['1.000894'] == before
    selected, _ = runtime.view('Kết quả và giấy tờ cần nộp là gì?', ['1.000894'], procedures)
    assert selected['1.000894']['ho_so']


def test_search_cache_reuses_scores_and_invalidates_after_edit(retriever):
    proc = {'ma_thu_tuc': 'A', 'ten': 'Thủ tục Alpha', 'trinh_tu': ['Nộp hồ sơ Alpha']}
    retriever.upsert(proc)
    original = retriever.rerank; calls = []
    def rerank(q, texts): calls.append(q); return original(q, texts)
    retriever.rerank = rerank
    first = retriever.search('Alpha'); second = retriever.search('Alpha')
    assert first[:2] == second[:2] and len(calls) == 1 and retriever.search_profile['cache_hit']
    first[0].clear(); first[1].clear()
    assert retriever.search('Alpha')[0] == ['A']
    retriever.upsert({**proc, 'ten': 'Tên đã sửa Alpha'})
    assert retriever.search('Alpha')[2]['A']['ten'] == 'Tên đã sửa Alpha' and len(calls) == 2
    retriever.delete('A'); assert retriever.search('Alpha')[0] == []


def test_search_cache_cannot_cross_scope_or_revision(retriever):
    for pid, code in [(1, 'A'), (2, 'B')]:
        proc = {'ma_thu_tuc': code, 'ten': 'Thủ tục ' + code}
        retriever.apply_sync(pid, {'version': 1, 'code': code, 'active': True, 'procedure': proc})
    def scope(pid, code, version=1):
        return retriever.scoped_state([SourceVersion(procedure_id=pid, code=code, version=version)])
    assert retriever.search('Thủ tục', scope(1, 'A'))[0] == ['A']
    assert retriever.search('Thủ tục', scope(2, 'B'))[0] == ['B']
    assert not retriever.search_profile['cache_hit']
    assert retriever.search('Thủ tục', scope(1, 'A'))[0] == ['A'] and retriever.search_profile['cache_hit']
    assert retriever.search('Thủ tục', scope(1, 'A', 2))[0] == []
