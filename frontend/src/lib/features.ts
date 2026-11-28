// JARVIS AI feature flags (build-time, via Vite env).
//
// Local models (Ollama download/installed lists, local cost card, local
// inference-source settings) are hidden by default: JARVIS AI runs on Gemini
// in the cloud. Build with VITE_JARVIS_LOCAL_MODELS=1 to bring them back.
export const LOCAL_MODELS_ENABLED = import.meta.env.VITE_JARVIS_LOCAL_MODELS === '1';
