import { useEffect, useRef, useCallback, useState } from 'react';
import { getBase } from '../lib/api';

/** Returns true when the wake word WebSocket endpoint is available. */
async function probeWakeWord(): Promise<boolean> {
  try {
    const base = getBase();
    const url = base
      ? `${base.replace(/^https?/, 'ws')}/v1/speech/wakeword`
      : `ws://${window.location.host}/v1/speech/wakeword`;
    const ws = new WebSocket(url);
    return await new Promise<boolean>((resolve) => {
      ws.onopen = () => { ws.close(); resolve(true); };
      ws.onerror = () => resolve(false);
      setTimeout(() => { ws.close(); resolve(false); }, 3000);
    });
  } catch {
    return false;
  }
}

export interface UseWakeWordOptions {
  enabled: boolean;
  onDetected: () => void;
}

export interface UseWakeWordResult {
  listening: boolean;
  available: boolean | null; // null = unknown (probe in progress)
}

/**
 * Streams 16 kHz int16 PCM from the microphone to the backend wake-word
 * WebSocket. Calls onDetected when "Hey Jarvis" is heard.
 */
export function useWakeWord({ enabled, onDetected }: UseWakeWordOptions): UseWakeWordResult {
  const [listening, setListening] = useState(false);
  const [available, setAvailable] = useState<boolean | null>(null);

  const wsRef = useRef<WebSocket | null>(null);
  const audioCtxRef = useRef<AudioContext | null>(null);
  const processorRef = useRef<ScriptProcessorNode | null>(null);
  const streamRef = useRef<MediaStream | null>(null);
  // Keep callback stable across renders without stale closure.
  const onDetectedRef = useRef(onDetected);
  onDetectedRef.current = onDetected;

  const stop = useCallback(() => {
    processorRef.current?.disconnect();
    processorRef.current = null;
    streamRef.current?.getTracks().forEach((t) => t.stop());
    streamRef.current = null;
    if (audioCtxRef.current && audioCtxRef.current.state !== 'closed') {
      audioCtxRef.current.close().catch(() => {});
    }
    audioCtxRef.current = null;
    if (wsRef.current) {
      wsRef.current.onmessage = null;
      wsRef.current.onclose = null;
      wsRef.current.close();
      wsRef.current = null;
    }
    setListening(false);
  }, []);

  const start = useCallback(async () => {
    if (!enabled || wsRef.current) return;

    try {
      const base = getBase();
      const wsUrl = base
        ? `${base.replace(/^https?/, 'ws')}/v1/speech/wakeword`
        : `ws://${window.location.host}/v1/speech/wakeword`;

      const stream = await navigator.mediaDevices.getUserMedia({ audio: true });
      streamRef.current = stream;

      const ws = new WebSocket(wsUrl);
      ws.binaryType = 'arraybuffer';

      ws.onmessage = (e) => {
        try {
          const msg = JSON.parse(e.data as string);
          if (msg.detected) onDetectedRef.current();
        } catch {}
      };

      ws.onclose = () => {
        setListening(false);
      };

      await new Promise<void>((resolve, reject) => {
        ws.onopen = () => resolve();
        ws.onerror = () => reject(new Error('WebSocket error'));
      });
      wsRef.current = ws;

      // 16 kHz context — most browsers honour this hint.
      const ctx = new AudioContext({ sampleRate: 16000 });
      audioCtxRef.current = ctx;
      const source = ctx.createMediaStreamSource(stream);

      // 4096 samples at 16 kHz = 256 ms per callback.
      // eslint-disable-next-line @typescript-eslint/no-deprecated
      const processor = ctx.createScriptProcessor(4096, 1, 1);
      processorRef.current = processor;

      processor.onaudioprocess = (e) => {
        if (wsRef.current?.readyState !== WebSocket.OPEN) return;
        const f32 = e.inputBuffer.getChannelData(0);
        const i16 = new Int16Array(f32.length);
        for (let i = 0; i < f32.length; i++) {
          i16[i] = Math.max(-32768, Math.min(32767, f32[i] * 32768));
        }
        wsRef.current.send(i16.buffer);
      };

      source.connect(processor);
      // Connect to destination to keep the audio graph alive (Chrome quirk).
      processor.connect(ctx.destination);
      setListening(true);
    } catch {
      stop();
    }
  }, [enabled, stop]);

  // Probe availability once.
  useEffect(() => {
    probeWakeWord().then(setAvailable);
  }, []);

  // Start/stop when enabled changes or component mounts/unmounts.
  useEffect(() => {
    if (enabled) {
      start();
    } else {
      stop();
    }
    return stop;
  }, [enabled, start, stop]);

  return { listening, available };
}
