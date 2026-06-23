"""
医保政策知识库与 PolicyAgent

职责：
  - PolicyKnowledgeBase：加载 backend/data/policies/ 下的 Markdown/TXT 政策文档，
    切分为段落/条款，建立关键词倒排索引，支持关键词检索与可选的 OpenAI 语义检索。
  - PolicyAgent：接收用户政策咨询，检索相关条款，生成带出处引用的回答。

设计原则：
  - 不依赖额外重型包：优先使用简单中文分词 + 倒排索引；若安装了 scikit-learn/jieba 则启用 TF-IDF。
  - 若配置了 OPENAI_API_KEY，则启用语义嵌入检索作为补充。
"""

from __future__ import annotations

import json
import logging
import re
from dataclasses import dataclass, field
from pathlib import Path
from typing import Any

import numpy as np

from config import settings

logger = logging.getLogger(__name__)

POLICIES_DIR = Path(__file__).resolve().parent.parent / "data" / "policies"

# 简单中文停用词，避免高频虚词干扰
_STOPWORDS = {
    "的", "了", "在", "是", "我", "有", "和", "就", "不", "人", "都", "一", "一个", "上", "也",
    "很", "到", "说", "要", "去", "你", "会", "着", "没有", "看", "好", "自己", "这", "那",
    "之", "与", "及", "等", "或", "可以", "应当", "需要", "进行", "根据", "按照", "执行", "规定",
    "关于", "及其", "予以", "给予", "对", "为", "将", "被", "让", "向", "从", "以", "把",
}


try:
    import jieba
    _HAS_JIEBA = True
except Exception:
    _HAS_JIEBA = False

try:
    from sklearn.feature_extraction.text import TfidfVectorizer
    from sklearn.metrics.pairwise import cosine_similarity
    _HAS_SKLEARN = True
except Exception:
    _HAS_SKLEARN = False


def _tokenize(text: str) -> list[str]:
    """中文分词，优先使用 jieba，否则生成 2/3-gram 作为 fallback。"""
    text = text.lower()
    if _HAS_JIEBA:
        words = list(jieba.cut(text))
        return [w.strip() for w in words if w.strip() and w.strip() not in _STOPWORDS and len(w.strip()) > 1]

    # Fallback：英文/数字单词 + 中文 2-gram/3-gram
    tokens: list[str] = []
    tokens.extend(re.findall(r"[a-z0-9]+", text))
    for seq in re.findall(r"[一-鿿]+", text):
        if len(seq) == 2:
            tokens.append(seq)
        elif len(seq) == 3:
            tokens.append(seq)
        elif len(seq) >= 4:
            tokens.extend(seq[i:i + 2] for i in range(len(seq) - 1))
            tokens.extend(seq[i:i + 3] for i in range(len(seq) - 2))
    return [t for t in tokens if t not in _STOPWORDS and len(t) > 1]


@dataclass
class PolicyChunk:
    """政策文档切片"""
    id: str
    title: str
    section: str
    content: str
    source_file: str
    source_path: str = ""
    keywords: list[str] = field(default_factory=list)

    def to_dict(self) -> dict[str, Any]:
        return {
            "id": self.id,
            "title": self.title,
            "section": self.section,
            "content": self.content,
            "source_file": self.source_file,
            "source_path": self.source_path,
        }


class PolicyKnowledgeBase:
    """政策知识库：文档加载、切分、索引、检索。"""

    def __init__(self, policies_dir: Path | str | None = None) -> None:
        self._dir = Path(policies_dir) if policies_dir else POLICIES_DIR
        self._chunks: list[PolicyChunk] = []
        self._index: dict[str, set[str]] = {}  # term -> chunk ids
        self._chunk_by_id: dict[str, PolicyChunk] = {}
        self._tfidf_matrix: Any | None = None
        self._vectorizer: Any | None = None
        self._embeddings: dict[str, np.ndarray] = {}
        self._openai_available = bool(settings.openai_api_key)
        self._loaded = False

    def load(self) -> None:
        if self._loaded:
            return
        self._chunks = self._load_documents()
        self._chunk_by_id = {c.id: c for c in self._chunks}
        self._build_inverted_index()
        if _HAS_SKLEARN and len(self._chunks) > 0:
            self._build_tfidf()
        if self._openai_available:
            self._preload_embeddings()
        self._loaded = True
        logger.info("PolicyKnowledgeBase loaded: %d chunks from %s", len(self._chunks), self._dir)

    def _load_documents(self) -> list[PolicyChunk]:
        chunks: list[PolicyChunk] = []
        if not self._dir.exists():
            logger.warning("Policies directory not found: %s", self._dir)
            return chunks

        chunk_counter = 0
        for path in sorted(self._dir.iterdir()):
            if path.suffix.lower() not in (".md", ".txt"):
                continue
            text = path.read_text(encoding="utf-8")
            title = path.stem
            sections = self._split_sections(text)
            for section_title, section_body in sections:
                for paragraph in self._split_paragraphs(section_body):
                    content = paragraph.strip()
                    if len(content) < 10:
                        continue
                    chunk_counter += 1
                    chunk_id = f"{path.stem}-{chunk_counter:04d}"
                    keywords = _tokenize(f"{title} {section_title} {content}")
                    chunks.append(PolicyChunk(
                        id=chunk_id,
                        title=title,
                        section=section_title,
                        content=content,
                        source_file=path.name,
                        source_path=f"/data/policies/{path.name}",
                        keywords=keywords,
                    ))
        return chunks

    @staticmethod
    def _split_sections(text: str) -> list[tuple[str, str]]:
        """按 Markdown 标题拆分章节。"""
        lines = text.splitlines()
        sections: list[tuple[str, str]] = []
        current_title = "概述"
        current_lines: list[str] = []

        for line in lines:
            header_match = re.match(r"^#+\s*(.+)$", line.strip())
            if header_match:
                if current_lines:
                    sections.append((current_title, "\n".join(current_lines)))
                current_title = header_match.group(1).strip()
                current_lines = []
            else:
                current_lines.append(line)
        if current_lines:
            sections.append((current_title, "\n".join(current_lines)))
        return sections

    @staticmethod
    def _split_paragraphs(text: str) -> list[str]:
        """按空行拆分段落，同时保留列表项语义。"""
        # 将列表项合并到同一段落，避免切得太碎
        lines = text.splitlines()
        paragraphs: list[str] = []
        buf: list[str] = []

        def flush() -> None:
            nonlocal buf
            if buf:
                paragraphs.append("\n".join(buf))
                buf = []

        for line in lines:
            stripped = line.strip()
            if not stripped:
                flush()
                continue
            # 列表项继续追加
            if re.match(r"^[\d\-\*•]\s+", stripped):
                buf.append(stripped)
            else:
                if buf and re.match(r"^[\d\-\*•]\s+", buf[-1]):
                    buf.append(stripped)
                else:
                    flush()
                    buf.append(stripped)
        flush()
        return [p for p in paragraphs if len(p.strip()) >= 10]

    def _build_inverted_index(self) -> None:
        self._index = {}
        for chunk in self._chunks:
            for term in set(chunk.keywords):
                self._index.setdefault(term, set()).add(chunk.id)

    def _build_tfidf(self) -> None:
        corpus = [" ".join(c.keywords) for c in self._chunks]
        self._vectorizer = TfidfVectorizer(tokenizer=_tokenize, lowercase=True, token_pattern=None)
        self._tfidf_matrix = self._vectorizer.fit_transform(corpus)

    def _preload_embeddings(self) -> None:
        """预计算所有政策切片的 OpenAI 嵌入，用于语义检索。"""
        try:
            from services.ai_service import get_openai_client
            client = get_openai_client()
            if client is None:
                return
            texts = [f"{c.title} {c.section} {c.content}" for c in self._chunks]
            # 分批，每批 32 条
            batch_size = 32
            for i in range(0, len(texts), batch_size):
                batch_texts = texts[i:i + batch_size]
                resp = client.embeddings.create(
                    input=batch_texts,
                    model="text-embedding-3-small",
                )
                for j, item in enumerate(resp.data):
                    self._embeddings[self._chunks[i + j].id] = np.array(item.embedding, dtype=np.float32)
            logger.info("Policy embeddings preloaded: %d chunks", len(self._embeddings))
        except Exception as e:
            logger.warning("Policy embedding preload failed: %s", e)
            self._openai_available = False

    def keyword_search(self, query: str, top_k: int = 5) -> list[tuple[PolicyChunk, float]]:
        """基于倒排索引的关键词检索，返回 (chunk, score) 列表。"""
        if not self._loaded:
            self.load()
        query_terms = _tokenize(query)
        if not query_terms:
            return []

        scores: dict[str, float] = {}
        for term in query_terms:
            for chunk_id in self._index.get(term, set()):
                scores[chunk_id] = scores.get(chunk_id, 0.0) + 1.0

        # 考虑词频和文档长度做一点平滑
        results: list[tuple[PolicyChunk, float]] = []
        for chunk_id, raw_score in scores.items():
            chunk = self._chunk_by_id.get(chunk_id)
            if not chunk:
                continue
            # 简单 BM25-ish 加权：命中词在文档中的密度
            matched_terms = set(query_terms) & set(chunk.keywords)
            density = len(matched_terms) / max(len(set(chunk.keywords)), 1)
            score = raw_score * (1 + density)
            results.append((chunk, score))

        results.sort(key=lambda x: x[1], reverse=True)
        return results[:top_k]

    def semantic_search(self, query: str, top_k: int = 5) -> list[tuple[PolicyChunk, float]]:
        """基于 OpenAI 嵌入的语义检索（可选）。"""
        if not self._loaded:
            self.load()
        if not self._openai_available or not self._embeddings:
            return []
        try:
            from services.ai_service import get_openai_client
            client = get_openai_client()
            if client is None:
                return []
            resp = client.embeddings.create(
                input=[query],
                model="text-embedding-3-small",
            )
            query_vec = np.array(resp.data[0].embedding, dtype=np.float32)

            scores: list[tuple[PolicyChunk, float]] = []
            for chunk in self._chunks:
                emb = self._embeddings.get(chunk.id)
                if emb is None:
                    continue
                sim = float(np.dot(query_vec, emb) / (np.linalg.norm(query_vec) * np.linalg.norm(emb) + 1e-9))
                scores.append((chunk, sim))
            scores.sort(key=lambda x: x[1], reverse=True)
            return scores[:top_k]
        except Exception as e:
            logger.warning("Semantic search failed: %s", e)
            return []

    def tfidf_search(self, query: str, top_k: int = 5) -> list[tuple[PolicyChunk, float]]:
        """基于 TF-IDF 的检索（需 scikit-learn）。"""
        if not self._loaded:
            self.load()
        if self._tfidf_matrix is None or self._vectorizer is None:
            return []
        try:
            query_vec = self._vectorizer.transform([" ".join(_tokenize(query))])
            sims = cosine_similarity(query_vec, self._tfidf_matrix).flatten()
            top_indices = np.argsort(sims)[::-1][:top_k]
            return [(self._chunks[i], float(sims[i])) for i in top_indices if sims[i] > 0]
        except Exception as e:
            logger.warning("TF-IDF search failed: %s", e)
            return []

    def search(self, query: str, top_k: int = 5) -> list[tuple[PolicyChunk, float]]:
        """综合检索：优先语义 + TF-IDF，再叠加关键词结果。"""
        if not self._loaded:
            self.load()
        semantic = self.semantic_search(query, top_k=top_k)
        tfidf = self.tfidf_search(query, top_k=top_k)
        keyword = self.keyword_search(query, top_k=top_k)

        merged: dict[str, tuple[PolicyChunk, float]] = {}
        for chunk, score in semantic:
            merged[chunk.id] = (chunk, max(merged.get(chunk.id, (chunk, 0.0))[1], score * 1.0))
        for chunk, score in tfidf:
            merged[chunk.id] = (chunk, max(merged.get(chunk.id, (chunk, 0.0))[1], score * 0.9))
        for chunk, score in keyword:
            merged[chunk.id] = (chunk, max(merged.get(chunk.id, (chunk, 0.0))[1], score * 0.8))

        results = sorted(merged.values(), key=lambda x: x[1], reverse=True)
        return results[:top_k]

    def list_sources(self) -> list[dict[str, Any]]:
        if not self._loaded:
            self.load()
        files: dict[str, dict[str, Any]] = {}
        for c in self._chunks:
            if c.source_file not in files:
                files[c.source_file] = {
                    "file": c.source_file,
                    "title": c.title,
                    "sections": [],
                    "chunk_count": 0,
                }
            if c.section not in files[c.source_file]["sections"]:
                files[c.source_file]["sections"].append(c.section)
            files[c.source_file]["chunk_count"] += 1
        return list(files.values())


class PolicyAgent:
    """政策咨询 Agent：检索政策知识库，生成带引用的自然语言回答。"""

    def __init__(self, knowledge_base: PolicyKnowledgeBase | None = None) -> None:
        self._kb = knowledge_base or PolicyKnowledgeBase()

    def answer(self, question: str, top_k: int = 4) -> dict[str, Any]:
        """返回结构化回答。"""
        results = self._kb.search(question, top_k=top_k)
        if not results:
            return {
                "answer": "暂未找到与该问题直接相关的政策条款。建议您：\n1. 换种方式描述问题\n2. 选择下方具体经办事项查看步骤与政策依据",
                "sources": [],
                "confidence": 0.0,
            }

        sources = [chunk.to_dict() for chunk, _ in results]
        context = "\n\n".join(
            f"【出处：{chunk.title} - {chunk.section}】\n{chunk.content}"
            for chunk, _ in results
        )

        # 尝试使用 LLM 生成回答
        answer_text = self._generate_with_llm(question, context)
        if answer_text is None:
            # fallback：直接拼接相关条款
            answer_text = self._fallback_answer(question, results)

        # 置信度：综合检索分数与命中的查询词覆盖度
        query_terms = set(_tokenize(question))
        best_chunk, best_score = results[0]
        matched_terms = query_terms & set(best_chunk.keywords)
        coverage = len(matched_terms) / max(len(query_terms), 1)
        if best_score <= 1.0:
            # 语义/TF-IDF 分数在 0-1 之间
            confidence = 0.5 + best_score * 0.45
        else:
            # 关键词分数无上限，按覆盖度估算
            confidence = 0.6 + coverage * 0.35
        confidence = min(0.95, max(0.5, confidence))

        return {
            "answer": answer_text,
            "sources": sources,
            "confidence": round(confidence, 2),
        }

    def _generate_with_llm(self, question: str, context: str) -> str | None:
        try:
            from services.ai_service import get_openai_client
            client = get_openai_client()
            if client is None:
                return None

            system_prompt = (
                "你是医保政策咨询助手。请根据提供的政策条款，用简洁、准确、口语化的中文回答用户问题。"
                "回答必须基于提供的政策条款，不要编造。如果条款中没有相关信息，请明确说明。"
                "在回答末尾列出引用的政策文件名和章节标题。"
            )
            user_prompt = f"用户问题：{question}\n\n相关政策条款：\n{context}\n\n请给出回答："

            resp = client.chat.completions.create(
                model=settings.openai_model,
                messages=[
                    {"role": "system", "content": system_prompt},
                    {"role": "user", "content": user_prompt},
                ],
                temperature=0.3,
                max_tokens=600,
            )
            return resp.choices[0].message.content or ""
        except Exception as e:
            logger.warning("PolicyAgent LLM generation failed: %s", e)
            return None

    @staticmethod
    def _fallback_answer(question: str, results: list[tuple[PolicyChunk, float]]) -> str:
        lines = [f"关于「{question}」，为您找到以下相关政策条款："]
        for idx, (chunk, _) in enumerate(results, 1):
            lines.append(f"\n{idx}. 【{chunk.title} - {chunk.section}】")
            lines.append(chunk.content)
        lines.append("\n如需更详细解释，请告诉我具体经办事项。")
        return "\n".join(lines)


# ── 单例 ──
_policy_kb: PolicyKnowledgeBase | None = None
_policy_agent: PolicyAgent | None = None


def get_policy_knowledge_base() -> PolicyKnowledgeBase:
    global _policy_kb
    if _policy_kb is None:
        _policy_kb = PolicyKnowledgeBase()
        _policy_kb.load()
    return _policy_kb


def get_policy_agent() -> PolicyAgent:
    global _policy_agent
    if _policy_agent is None:
        _policy_agent = PolicyAgent(get_policy_knowledge_base())
    return _policy_agent
