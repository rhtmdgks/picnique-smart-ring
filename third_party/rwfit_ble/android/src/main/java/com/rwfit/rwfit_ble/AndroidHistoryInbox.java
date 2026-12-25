package com.rwfit.rwfit_ble;

import android.content.Context;
import android.util.AtomicFile;

import com.alibaba.fastjson.JSON;
import com.alibaba.fastjson.JSONArray;
import com.alibaba.fastjson.JSONObject;

import java.io.File;
import java.io.FileOutputStream;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.util.Arrays;
import java.util.HashSet;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

/** App-private replay queue. Access from the shared worker only. */
final class AndroidHistoryInbox {
    private static final int MAX_BATCHES = 128;
    private static final int MAX_BYTES = 4 * 1024 * 1024;
    private static final Set<String> TYPES = new HashSet<>(Arrays.asList(
            "step", "sleep", "hr", "bp", "bo", "temp", "pressure", "bloodSugar", "hrv", "muslimCount"));

    static final ExecutorService IO = Executors.newSingleThreadExecutor(r -> {
        Thread t = new Thread(r, "rwfit-history-inbox");
        t.setDaemon(true);
        return t;
    });

    private final File base;
    private final AtomicFile file;

    AndroidHistoryInbox(Context context) {
        base = new File(context.getNoBackupFilesDir(), "rwfit-health-history-v1.json");
        file = new AtomicFile(base);
    }

    JSONArray read() throws IOException {
        File backup = new File(base.getPath() + ".bak");
        if (!base.exists() && !backup.exists()) return new JSONArray();
        if (base.length() > MAX_BYTES || backup.length() > MAX_BYTES) {
            throw new IOException("History inbox exceeds byte limit");
        }
        try {
            JSONArray records = JSON.parseArray(new String(file.readFully(), StandardCharsets.UTF_8));
            if (records == null || records.size() > MAX_BATCHES) throw new IOException("Invalid history inbox");
            for (Object entry : records) {
                if (!(entry instanceof JSONObject)) throw new IOException("Invalid history batch");
                JSONObject record = (JSONObject) entry;
                if (!TYPES.contains(record.getString("type"))
                        || !(record.get("data") instanceof JSONArray)
                        || !validBatchId(record.getString("batchId"))
                        || record.getString("sourceRing") == null
                        || record.getString("sourceRing").isEmpty()) {
                    throw new IOException("Invalid history batch metadata");
                }
            }
            return records;
        } catch (RuntimeException malformed) {
            throw new IOException("Invalid history inbox", malformed);
        }
    }

    void prepare() throws IOException {
        if (read().size() >= MAX_BATCHES || base.length() >= MAX_BYTES) {
            throw new IOException("History inbox is full");
        }
    }

    JSONObject add(String sourceRing, JSONObject record) throws IOException {
        String type = record.getString("type");
        Object data = record.get("data");
        if (!TYPES.contains(type) || !(data instanceof JSONArray)) throw new IOException("Invalid history data");
        if (((JSONArray) data).isEmpty()) return null;

        JSONObject batch = new JSONObject(true);
        batch.put("type", type);
        batch.put("data", data);
        batch.put("sourceRing", sourceRing);
        Object requestId = record.get("requestId");
        if (requestId instanceof String) batch.put("requestId", requestId);
        batch.put("batchId", UUID.randomUUID().toString());
        JSONArray records = read();
        if (records.size() >= MAX_BATCHES) throw new IOException("History inbox is full");
        records.add(batch);
        write(records);
        return batch;
    }

    static boolean validBatchId(String id) {
        if (id == null || id.length() != 36) return false;
        try {
            return UUID.fromString(id).toString().equals(id);
        } catch (IllegalArgumentException invalid) {
            return false;
        }
    }

    void acknowledge(String id) throws IOException {
        if (!validBatchId(id)) throw new IOException("Invalid history batch ID");
        JSONArray records = read();
        for (int i = 0; i < records.size(); i++) {
            if (id.equals(records.getJSONObject(i).getString("batchId"))) {
                records.remove(i);
                write(records);
                return;
            }
        }
    }

    private void write(JSONArray records) throws IOException {
        byte[] bytes = JSON.toJSONString(records).getBytes(StandardCharsets.UTF_8);
        if (bytes.length > MAX_BYTES) throw new IOException("History inbox is full");
        FileOutputStream out = file.startWrite();
        try {
            out.write(bytes);
            out.getFD().sync();
            file.finishWrite(out);
        } catch (IOException | RuntimeException failure) {
            file.failWrite(out);
            throw failure;
        }
        byte[] reread = file.readFully();
        if (!Arrays.equals(bytes, reread)) throw new IOException("History inbox commit not confirmed");
    }
}
