"""RESQNET AI Triage Service (port 8001)."""
from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from analyzer import AnalyzeRequest, AnalyzeResponse, BaseAnalyzer, get_analyzer

app = FastAPI(title="RESQNET AI Service", version="1.0.0")
app.add_middleware(CORSMiddleware, allow_origins=["*"], allow_methods=["*"], allow_headers=["*"])

analyzer: BaseAnalyzer = get_analyzer()


@app.get("/health")
def health():
    return {"ok": True, "engine": "rule_based_multilingual"}


@app.post("/analyze", response_model=AnalyzeResponse)
def analyze(req: AnalyzeRequest):
    return analyzer.analyze(req)
