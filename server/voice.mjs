// Accept only mono 16-bit little-endian PCM at 16 kHz, up to 20 seconds.
// Construct the WAV header here so the duration is bounded by the byte count.
export function voiceInput({audio, language}) {
  if (!['fr', 'en', 'ar'].includes(language) || typeof audio !== 'string' ||
      audio.length > 853336) throw new Error('Invalid recording');
  const pcm = Buffer.from(audio, 'base64');
  if (pcm.length < 6400 || pcm.length > 640000 || pcm.length % 2 ||
      pcm.toString('base64') !== audio) throw new Error('Invalid PCM');
  const header = Buffer.alloc(44);
  header.write('RIFF');
  header.writeUInt32LE(36 + pcm.length, 4);
  header.write('WAVEfmt ', 8);
  header.writeUInt32LE(16, 16);
  header.writeUInt16LE(1, 20);
  header.writeUInt16LE(1, 22);
  header.writeUInt32LE(16000, 24);
  header.writeUInt32LE(32000, 28);
  header.writeUInt16LE(2, 32);
  header.writeUInt16LE(16, 34);
  header.write('data', 36);
  header.writeUInt32LE(pcm.length, 40);
  const form = new FormData();
  form.set('model', 'gpt-transcribe');
  form.append('languages[]', language);
  form.set('prompt', 'Short personal expense notes in Moroccan dirhams (MAD). Use digits for spoken amounts. Preserve the original language.');
  form.set('file', new Blob([header, pcm], {type: 'audio/wav'}), 'expense.wav');
  return form;
}

export async function transcribe(send, key, body) {
  const response = await send('https://api.openai.com/v1/audio/transcriptions', {
    method: 'POST', redirect: 'error', signal: AbortSignal.timeout(25000),
    headers: {Authorization: 'Bearer ' + key}, body,
  });
  if (!response.ok) return null;
  const {text} = await response.json();
  return typeof text === 'string' && text.length <= 1200 ? text.trim() : null;
}
