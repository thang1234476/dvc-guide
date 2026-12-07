import { useEffect, useRef, useState } from 'react';
import { Link, useSearchParams } from 'react-router';
import { Icon, PageHeading } from './ui.jsx';

export function AssistantPage({ request }) {
  const [params, setParams] = useSearchParams();
  const contextId = params.get('procedureId');
  const [context, setContext] = useState(null);
  const [question, setQuestion] = useState('');
  const [messages, setMessages] = useState([]);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');
  const pending = useRef(null);
  const bottom = useRef(null);

  useEffect(() => {
    const controller = new AbortController();
    pending.current?.abort(); setBusy(false); setMessages([]); setError(''); setContext(null);
    if (contextId) {
      request(`/admin/procedures/${contextId}`, { signal: controller.signal })
        .then(detail => { if (!controller.signal.aborted) setContext(detail.procedure); })
        .catch(failure => { if (!controller.signal.aborted) setError(failure.message); });
    }
    return () => { controller.abort(); pending.current?.abort(); };
  }, [contextId, request]);
  useEffect(() => { bottom.current?.scrollIntoView({ block: 'nearest' }); }, [messages, busy]);

  async function send(text, selected = null) {
    const value = text.trim();
    if (!value || busy) return;
    const controller = new AbortController(); pending.current = controller;
    setBusy(true); setError(''); setQuestion('');
    const before = messages;
    setMessages([...before, { role: 'user', content: value }]);
    try {
      const reply = await request('/admin/assistant/query', { method: 'POST', signal: controller.signal,
        body: { question: value, procedureId: selected?.id ?? (contextId ? Number(contextId) : null),
          history: before.slice(-6).map(m => ({ role: m.role, content: m.content, sources: m.sourceCodes ?? [] })) } });
      if (!controller.signal.aborted) setMessages([...before, { role: 'user', content: value },
        { role: 'assistant', content: reply.answer, question: value, ...reply }]);
    } catch (failure) {
      if (!controller.signal.aborted) { setError(failure.message); setMessages(before); setQuestion(value); }
    } finally { if (!controller.signal.aborted) setBusy(false); }
  }

  return <>
    <PageHeading title="Thử trợ lý AI" eyebrow="HỎI ĐÁP THỦ TỤC"
      description="Hỏi một nội dung cần biết, sau đó mở chi tiết thủ tục để đối chiếu đầy đủ.">
      <button disabled={busy} onClick={() => { setMessages([]); setError(''); setQuestion(''); }}><Icon name="plus" />Cuộc hỏi mới</button>
    </PageHeading>
    {contextId && <div className="sync-info">
      <span>{context ? <>Đang hỏi về <strong>{context.code} — {context.name}</strong></> : 'Đang mở thủ tục đã chọn…'}</span>
      {context && <Link className="button-link button-small" to={`/admin/procedures?procedureId=${context.id}`}><Icon name="document" />Xem chi tiết</Link>}
      <button className="button-small" disabled={busy} onClick={() => setParams({})}>Tự tìm thủ tục</button>
    </div>}
    {context && context.status !== 'dang_dung' && <p className="notice">Thủ tục này chưa đang áp dụng. Chọn thủ tục đang áp dụng và đồng bộ RAG trước khi hỏi.</p>}
    <section className="panel assistant-panel" aria-label="Thử hỏi đáp AI">
      <div className="assistant-thread" aria-live="polite" aria-busy={busy}>
        {!messages.length && <div className="empty-state"><span className="empty-icon"><Icon name="chat" /></span>
          <h2>Bạn muốn biết điều gì?</h2><p className="muted">Có thể hỏi về giấy tờ, cách nộp, thời hạn, lệ phí hoặc biểu mẫu.</p>
          <p className="muted">Đây là phiên thử trong admin; lịch sử chỉ giữ trong trang này.</p></div>}
        {messages.map((message, index) => <article key={index} className={`assistant-message ${message.role}`}>
          <p className="eyebrow">{message.role === 'user' ? 'BẠN' : 'TRỢ LÝ'}</p>
          <div className="assistant-answer">{message.content}</div>
          {message.role === 'assistant' && <>
            {message.assistant?.answerScope === 'overview' && <p className="assistant-caption muted">Bản tóm tắt — xem chi tiết để đọc đầy đủ điều kiện và lưu ý.</p>}
            {message.assistant?.procedures?.length > 0 && <div className="assistant-sources">{message.assistant.procedures.map(p =>
              <Link className="assistant-source" key={p.id} to={`/admin/procedures?procedureId=${p.id}`}>
                <Icon name="document" /><span><strong>{p.code}</strong><small>{p.name}</small>{p.agencyName && <small>Cơ quan thực hiện: {p.agencyName}</small>}</span><span className="assistant-source-action">Xem chi tiết</span><Icon name="right" />
              </Link>)}</div>}
            {message.assistant?.options?.length > 0 && <div className="assistant-choices"><p>Chọn trường hợp phù hợp:</p>{message.assistant.options.map(p =>
              <button key={p.id} disabled={busy} onClick={() => send(message.question, p)}><span>{p.code} — {p.name}</span>{p.agencyName && <strong>Cơ quan thực hiện: {p.agencyName}</strong>}</button>)}</div>}
            {message.assistant?.related?.length > 0 && <div className="assistant-sources"><p className="muted">Thủ tục liên quan để bạn tham khảo:</p>{message.assistant.related.map(p =>
              <Link key={p.id} to={`/admin/procedures?procedureId=${p.id}`}>{p.code} — {p.name}{p.agencyName && ` — ${p.agencyName}`}</Link>)}</div>}
            {message.assistant?.forms?.length > 0 && <div className="assistant-sources">{message.assistant.forms.map((f, i) =>
              <a key={i} href={f.url} target="_blank" rel="noopener noreferrer"><Icon name="download" />{f.name || 'Mở biểu mẫu'}</a>)}</div>}
            {message.latencyMs != null && <small className="assistant-caption">Thời gian xử lý: {(message.latencyMs / 1000).toLocaleString('vi-VN', { maximumFractionDigits: 1 })} giây</small>}
          </>}
        </article>)}
        {busy && <p className="notice" role="status">Trợ lý đang tìm nguồn và chuẩn bị câu trả lời. Trên CPU, một số câu có thể mất vài phút.</p>}
        <div ref={bottom} />
      </div>
      <form className="assistant-composer" onSubmit={event => { event.preventDefault(); send(question); }}>
        <label htmlFor="assistant-question">Câu hỏi của bạn<textarea id="assistant-question" maxLength={2000} value={question}
          onChange={event => setQuestion(event.target.value)} placeholder="Ví dụ: Đăng ký kết hôn cần giấy tờ gì?" required disabled={busy} /></label>
        {error && <p className="error" role="alert">{error}</p>}
        <div className="form-actions"><button className="primary" disabled={busy || !question.trim() || (contextId && (!context || context.status !== 'dang_dung'))}>
          <Icon name="chat" />{busy ? 'Đang trả lời…' : 'Gửi câu hỏi'}</button><small>Thông tin tham khảo theo dữ liệu hiện có. Bạn có thể đối chiếu tại trang chi tiết.</small></div>
      </form>
    </section>
  </>;
}
