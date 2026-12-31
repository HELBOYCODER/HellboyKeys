package ir.hellboykeys.keyboard;

import android.content.Context;
import android.content.res.AssetManager;
import android.media.AudioFormat;
import android.media.AudioRecord;
import android.media.MediaRecorder;
import android.os.Handler;
import android.os.Looper;
import android.os.SystemClock;
import android.util.Log;

import org.json.JSONObject;
import org.vosk.LibVosk;
import org.vosk.LogLevel;
import org.vosk.Model;
import org.vosk.Recognizer;

import java.io.BufferedReader;
import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.io.InputStreamReader;
import java.io.OutputStream;
import java.nio.ByteBuffer;
import java.nio.ByteOrder;

/**
 * Offline speech-to-text for HellboyKeys using Vosk (Kaldi) with small Persian and English
 * models bundled in the APK. The microphone path (AudioRecord 16 kHz PCM) and the sample-file
 * test path share the same Recognizer code, so a file test exercises the real pipeline.
 */
public final class VoiceEngine {
    private static final String TAG = "HellboyKeys";
    public static final int SAMPLE_RATE = 16000;

    public interface Callback {
        void onPreparing(boolean modelAlreadyLoaded);
        void onListening();
        void onPartial(String text);
        void onLevel(float level);
        void onFinal(String text);
        void onCancelled();
        void onError(String message);
    }

    private static volatile VoiceEngine instance;

    public static VoiceEngine get(Context ctx) {
        if (instance == null) {
            synchronized (VoiceEngine.class) {
                if (instance == null) instance = new VoiceEngine(ctx.getApplicationContext());
            }
        }
        return instance;
    }

    private final Context appCtx;
    private final Handler main = new Handler(Looper.getMainLooper());
    private final Model[] models = new Model[2];
    private final boolean[] extracting = new boolean[2];
    private Thread worker;
    private volatile boolean stopRequested;
    private volatile boolean cancelRequested;
    private volatile boolean running;

    private VoiceEngine(Context ctx) {
        appCtx = ctx;
        LibVosk.setLogLevel(LogLevel.WARNINGS);
    }

    public boolean isRunning() {
        return running;
    }

    /** Starts microphone recording (or the bundled sample in debug mode). Callback on main thread. */
    public void start(final int lang, final boolean debugSample, final Callback cb) {
        if (running) return;
        running = true;
        stopRequested = false;
        cancelRequested = false;
        worker = new Thread(new Runnable() {
            @Override
            public void run() {
                runSession(lang, debugSample, cb);
            }
        }, "hellboy-voice");
        worker.start();
    }

    public void requestStop() {
        stopRequested = true;
    }

    public void requestCancel() {
        cancelRequested = true;
        stopRequested = true;
    }

    /** Transcribes a bundled sample WAV with the same pipeline (used by the settings screen test). */
    public void transcribeSample(final int lang, final Callback cb) {
        if (running) return;
        running = true;
        stopRequested = false;
        cancelRequested = false;
        worker = new Thread(new Runnable() {
            @Override
            public void run() {
                try {
                    final boolean cached = models[lang] != null;
                    post(cb, new Runnable() {
                        @Override
                        public void run() {
                            cb.onPreparing(cached);
                        }
                    });
                    Model m = ensureModel(lang);
                    if (m == null) {
                        throw new IllegalStateException("model load failed");
                    }
                    Recognizer rec = new Recognizer(m, SAMPLE_RATE);
                    byte[] wav = readAsset("samples/" + langName(lang) + "_sample.wav");
                    short[] pcm = wavToPcm(wav);
                    StringBuilder seg = new StringBuilder();
                    int step = 4000;
                    for (int off = 0; off < pcm.length; off += step) {
                        int n = Math.min(step, pcm.length - off);
                        short[] chunk = new short[n];
                        System.arraycopy(pcm, off, chunk, 0, n);
                        boolean end = rec.acceptWaveForm(chunk, n);
                        if (end) appendText(seg, rec.getResult());
                        String partial = parse(rec.getPartialResult(), "partial");
                        if (!partial.isEmpty()) postPartial(cb, partial);
                        Thread.sleep(12);
                    }
                    appendText(seg, rec.getFinalResult());
                    rec.close();
                    final String text = seg.toString().trim();
                    post(cb, new Runnable() {
                        @Override
                        public void run() {
                            cb.onFinal(text);
                        }
                    });
                } catch (Throwable t) {
                    Log.e(TAG, "transcribeSample failed", t);
                    final String msg = "خطا در تبدیل صوت: " + t.getMessage();
                    post(cb, new Runnable() {
                        @Override
                        public void run() {
                            cb.onError(msg);
                        }
                    });
                } finally {
                    running = false;
                }
            }
        }, "hellboy-voice-test");
        worker.start();
    }

    private void runSession(final int lang, final boolean debugSample, final Callback cb) {
        AudioRecord recorder = null;
        Recognizer rec = null;
        try {
            final boolean cached = models[lang] != null;
            post(cb, new Runnable() {
                @Override
                public void run() {
                    cb.onPreparing(cached);
                }
            });
            Model m = ensureModel(lang);
            if (m == null) {
                throw new IllegalStateException("speech model could not be loaded");
            }
            rec = new Recognizer(m, SAMPLE_RATE);
            if (debugSample) {
                // Simulated recording: wait for stop, then feed the bundled sample wav.
                post(cb, new Runnable() {
                    @Override
                    public void run() {
                        cb.onListening();
                    }
                });
                long t0 = SystemClock.uptimeMillis();
                while (!stopRequested) {
                    final float lv = 0.25f + 0.25f * (float) Math.abs(Math.sin((SystemClock.uptimeMillis() - t0) / 160.0));
                    postLevel(cb, lv);
                    Thread.sleep(70);
                }
                if (cancelRequested) {
                    postCancelled(cb);
                    return;
                }
                byte[] wav = readAsset("samples/" + langName(lang) + "_sample.wav");
                short[] pcm = wavToPcm(wav);
                StringBuilder seg = new StringBuilder();
                int step = 3200;
                for (int off = 0; off < pcm.length; off += step) {
                    if (cancelRequested) {
                        postCancelled(cb);
                        return;
                    }
                    int n = Math.min(step, pcm.length - off);
                    short[] chunk = new short[n];
                    System.arraycopy(pcm, off, chunk, 0, n);
                    float sum = 0;
                    for (int i = 0; i < n; i++) {
                        float v = chunk[i] / 32768f;
                        sum += v * v;
                    }
                    postLevel(cb, Math.min(1f, (float) Math.sqrt(sum / n) * 9f));
                    boolean end = rec.acceptWaveForm(chunk, n);
                    if (end) appendText(seg, rec.getResult());
                    String partial = parse(rec.getPartialResult(), "partial");
                    if (!partial.isEmpty()) postPartial(cb, partial);
                    Thread.sleep(24);
                }
                appendText(seg, rec.getFinalResult());
                final String text = seg.toString().trim();
                if (text.isEmpty()) {
                    postError(cb, "صدایی تشخیص داده نشد");
                } else {
                    postFinal(cb, text);
                }
                return;
            }

            // ---- real microphone path
            int minBuf = AudioRecord.getMinBufferSize(SAMPLE_RATE, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT);
            if (minBuf <= 0) minBuf = 4096;
            int bufSize = Math.max(minBuf, 4096);
            try {
                recorder = new AudioRecord(MediaRecorder.AudioSource.VOICE_RECOGNITION, SAMPLE_RATE,
                        AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT, bufSize * 2);
            } catch (Throwable t) {
                Log.e(TAG, "AudioRecord create failed", t);
            }
            if (recorder == null || recorder.getState() != AudioRecord.STATE_INITIALIZED) {
                postError(cb, "میکروفون در دسترس نیست");
                return;
            }
            try {
                recorder.startRecording();
            } catch (Throwable t) {
                Log.e(TAG, "AudioRecord start failed", t);
                postError(cb, "ضبط صدا شروع نشد");
                return;
            }
            if (recorder.getRecordingState() != AudioRecord.RECORDSTATE_RECORDING) {
                postError(cb, "ضبط صدا شروع نشد");
                return;
            }
            final AudioRecord fr = recorder;
            post(cb, new Runnable() {
                @Override
                public void run() {
                    cb.onListening();
                }
            });
            short[] buf = new short[1600];
            StringBuilder seg = new StringBuilder();
            while (!stopRequested) {
                int n = fr.read(buf, 0, buf.length);
                if (n <= 0) {
                    Thread.sleep(10);
                    continue;
                }
                float sum = 0;
                for (int i = 0; i < n; i++) {
                    float v = buf[i] / 32768f;
                    sum += v * v;
                }
                float rms = (float) Math.sqrt(sum / Math.max(1, n));
                postLevel(cb, Math.min(1f, rms * 9f));
                boolean end = rec.acceptWaveForm(buf, n);
                if (end) appendText(seg, rec.getResult());
                String partial = parse(rec.getPartialResult(), "partial");
                if (!partial.isEmpty()) postPartial(cb, partial);
            }
            if (cancelRequested) {
                postCancelled(cb);
                return;
            }
            try {
                fr.stop();
            } catch (Throwable ignored) {
            }
            appendText(seg, rec.getFinalResult());
            final String text = seg.toString().trim();
            if (text.isEmpty()) {
                postError(cb, "صدایی تشخیص داده نشد");
            } else {
                postFinal(cb, text);
            }
        } catch (Throwable t) {
            Log.e(TAG, "voice session failed", t);
            if (cancelRequested) postCancelled(cb);
            else postError(cb, "خطا در تشخیص صوت");
        } finally {
            if (recorder != null) {
                try {
                    if (recorder.getRecordingState() == AudioRecord.RECORDSTATE_RECORDING) recorder.stop();
                } catch (Throwable ignored) {
                }
                try {
                    recorder.release();
                } catch (Throwable ignored) {
                }
            }
            if (rec != null) {
                try {
                    rec.close();
                } catch (Throwable ignored) {
                }
            }
            running = false;
        }
    }

    private static String langName(int lang) {
        return lang == 1 ? "fa" : "en";
    }

    private static void appendText(StringBuilder sb, String json) {
        String t = parse(json, "text");
        if (t == null || t.isEmpty()) return;
        if (sb.length() > 0) sb.append(' ');
        sb.append(t);
    }

    private static String parse(String json, String key) {
        if (json == null) return "";
        try {
            JSONObject o = new JSONObject(json);
            String v = o.optString(key, "");
            return v == null ? "" : v.trim();
        } catch (Throwable t) {
            return "";
        }
    }

    private void post(Callback cb, Runnable r) {
        main.post(r);
    }

    private void postLevel(final Callback cb, final float lv) {
        main.post(new Runnable() {
            @Override
            public void run() {
                cb.onLevel(lv);
            }
        });
    }

    private void postPartial(final Callback cb, final String t) {
        main.post(new Runnable() {
            @Override
            public void run() {
                cb.onPartial(t);
            }
        });
    }

    private void postFinal(final Callback cb, final String t) {
        main.post(new Runnable() {
            @Override
            public void run() {
                cb.onFinal(t);
            }
        });
    }

    private void postError(final Callback cb, final String msg) {
        main.post(new Runnable() {
            @Override
            public void run() {
                cb.onError(msg);
            }
        });
    }

    private void postCancelled(final Callback cb) {
        main.post(new Runnable() {
            @Override
            public void run() {
                cb.onCancelled();
            }
        });
    }

    // ------------------------------------------------------------------ models

    private synchronized Model ensureModel(int lang) throws Exception {
        if (models[lang] != null) return models[lang];
        File dir = new File(appCtx.getFilesDir(), "vosk-" + langName(lang));
        File marker = new File(dir, ".ready");
        if (!marker.exists()) {
            deleteRecursive(dir);
            dir.mkdirs();
            copyAssetDir("models/" + langName(lang), dir);
            marker.createNewFile();
        }
        long t0 = SystemClock.uptimeMillis();
        Model m = new Model(dir.getAbsolutePath());
        Log.d(TAG, "voice model " + langName(lang) + " loaded in " + (SystemClock.uptimeMillis() - t0) + " ms");
        models[lang] = m;
        return m;
    }

    private void deleteRecursive(File f) {
        if (f.isDirectory()) {
            File[] kids = f.listFiles();
            if (kids != null) for (File k : kids) deleteRecursive(k);
        }
        f.delete();
    }

    private void copyAssetDir(String path, File dest) throws Exception {
        AssetManager am = appCtx.getAssets();
        String[] list = am.list(path);
        if (list == null || list.length == 0) {
            // a file
            try (InputStream in = am.open(path); OutputStream out = new FileOutputStream(dest)) {
                byte[] buf = new byte[65536];
                int n;
                while ((n = in.read(buf)) > 0) out.write(buf, 0, n);
            }
            return;
        }
        dest.mkdirs();
        for (String name : list) {
            copyAssetDir(path + "/" + name, new File(dest, name));
        }
    }

    private byte[] readAsset(String path) throws Exception {
        try (InputStream in = appCtx.getAssets().open(path)) {
            ByteArrayOutputStream bos = new ByteArrayOutputStream();
            byte[] buf = new byte[8192];
            int n;
            while ((n = in.read(buf)) > 0) bos.write(buf, 0, n);
            return bos.toByteArray();
        }
    }

    /** Extracts 16 kHz mono 16-bit PCM from a RIFF/WAVE byte array (finds the data chunk). */
    static short[] wavToPcm(byte[] wav) {
        int off = 12;
        int dataOff = 44;
        int dataLen = wav.length - 44;
        while (off + 8 <= wav.length) {
            String id = new String(wav, off, 4);
            int size = ByteBuffer.wrap(wav, off + 4, 4).order(ByteOrder.LITTLE_ENDIAN).getInt();
            if (id.equals("data")) {
                dataOff = off + 8;
                dataLen = Math.min(size, wav.length - dataOff);
                break;
            }
            off += 8 + size + (size & 1);
        }
        if (dataLen < 0) dataLen = 0;
        short[] pcm = new short[dataLen / 2];
        ByteBuffer.wrap(wav, dataOff, dataLen).order(ByteOrder.LITTLE_ENDIAN).asShortBuffer().get(pcm);
        return pcm;
    }
}
