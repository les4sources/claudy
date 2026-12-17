import { Controller } from '@hotwired/stimulus';

// Les notes vocales d'un nœud de réseau (Michael, 2026-12-17).
//
// Le micro passe par MediaRecorder : « Enregistrer » demande le micro et
// démarre, « Arrêter » coupe, on réécoute, puis « Enregistrer la note » envoie
// le formulaire. L'enregistrement est glissé dans le champ fichier du
// formulaire (DataTransfer) : c'est une soumission Turbo ordinaire, multipart,
// qui répond par le Turbo Stream de la section. Sans MediaRecorder (ou micro
// refusé), le champ fichier se montre : on joint un mémo du téléphone.
//
// Le format est le premier que le navigateur sait enregistrer, mp4 d'abord :
// c'est celui que Safari, Chrome et Firefox savent tous RELIRE.
const MIME_TYPES = ['audio/mp4;codecs=mp4a.40.2', 'audio/mp4', 'audio/webm;codecs=opus', 'audio/webm', 'audio/ogg;codecs=opus'];
// Au-delà, on arrête de soi-même : une consigne tient en quelques minutes, et
// le serveur refuse les fichiers de plus de 25 Mo.
const MAX_SECONDS = 10 * 60;

export default class extends Controller {
  static targets = ['idle', 'startButton', 'fallback', 'file', 'duration', 'recording', 'timer', 'review', 'preview', 'submit', 'error'];

  connect() {
    this.supported = Boolean(window.MediaRecorder && navigator.mediaDevices?.getUserMedia && window.DataTransfer);
    if (!this.supported) this.showFallback();
  }

  disconnect() {
    this.disconnected = true;
    this.cleanup();
  }

  async start() {
    this.setError('');
    let stream;
    try {
      stream = await navigator.mediaDevices.getUserMedia({ audio: true });
    } catch (_error) {
      this.setError("Le micro n'est pas accessible : autorise-le dans ton navigateur, ou joins un mémo audio.");
      this.showFallback();
      return;
    }
    this.stream = stream;
    const mimeType = MIME_TYPES.find((type) => window.MediaRecorder.isTypeSupported?.(type));
    try {
      this.recorder = new window.MediaRecorder(stream, mimeType ? { mimeType } : undefined);
    } catch (_error) {
      this.cleanup();
      this.setError("Ce navigateur ne sait pas enregistrer : joins un mémo audio.");
      this.showFallback();
      return;
    }
    this.chunks = [];
    this.recorder.addEventListener('dataavailable', (event) => {
      if (event.data?.size) this.chunks.push(event.data);
    });
    this.recorder.addEventListener('stop', () => this.recorded());
    this.startedAt = Date.now();
    this.recorder.start(1000);
    this.tick();
    this.ticker = setInterval(() => this.tick(), 250);
    this.show('recording');
  }

  stop() {
    if (this.recorder?.state === 'recording') this.recorder.stop();
  }

  tick() {
    const seconds = Math.floor((Date.now() - this.startedAt) / 1000);
    if (this.hasTimerTarget) this.timerTarget.textContent = formatDuration(seconds);
    if (seconds >= MAX_SECONDS) this.stop();
  }

  recorded() {
    if (this.disconnected) return;
    const seconds = (Date.now() - this.startedAt) / 1000;
    clearInterval(this.ticker);
    this.stream?.getTracks().forEach((track) => track.stop());
    this.stream = null;
    const type = (this.recorder?.mimeType || this.chunks[0]?.type || 'audio/webm').split(';')[0];
    const blob = new Blob(this.chunks, { type });
    this.chunks = [];
    if (!blob.size) {
      this.setError("L'enregistrement est vide : réessaie.");
      this.show('idle');
      return;
    }
    const extension = type.includes('mp4') ? 'm4a' : type.includes('ogg') ? 'ogg' : 'webm';
    const file = new File([blob], `note-vocale.${extension}`, { type });
    const transfer = new DataTransfer();
    transfer.items.add(file);
    this.fileTarget.files = transfer.files;
    this.durationTarget.value = seconds.toFixed(1);
    this.setPreview(file);
    this.show('review');
  }

  // Un mémo choisi dans le téléphone (repli) : on le réécoute aussi.
  picked() {
    const file = this.fileTarget.files?.[0];
    if (!file) return;
    this.durationTarget.value = '';
    this.setPreview(file);
    this.show('review');
  }

  discard() {
    this.fileTarget.value = '';
    this.durationTarget.value = '';
    this.setPreview(null);
    this.setError('');
    this.show('idle');
  }

  sending() {
    if (this.hasSubmitTarget) {
      this.submitTarget.disabled = true;
      this.submitTarget.textContent = 'Envoi…';
    }
  }

  sent(event) {
    if (event.detail?.success) return;
    if (this.hasSubmitTarget) {
      this.submitTarget.disabled = false;
      this.submitTarget.textContent = 'Enregistrer la note';
    }
  }

  setPreview(file) {
    if (this.previewUrl) URL.revokeObjectURL(this.previewUrl);
    this.previewUrl = file ? URL.createObjectURL(file) : null;
    if (this.previewUrl) this.previewTarget.src = this.previewUrl;
    else this.previewTarget.removeAttribute('src');
  }

  show(state) {
    this.idleTarget.classList.toggle('hidden', state !== 'idle');
    this.recordingTarget.classList.toggle('hidden', state !== 'recording');
    this.recordingTarget.classList.toggle('flex', state === 'recording');
    this.reviewTarget.classList.toggle('hidden', state !== 'review');
  }

  showFallback() {
    if (!this.supported && this.hasStartButtonTarget) this.startButtonTarget.classList.add('hidden');
    this.fallbackTarget.classList.remove('hidden');
    this.fallbackTarget.classList.add('flex');
    if (!this.supported) {
      this.fallbackTarget.classList.add('h-12', 'rounded-lg', 'bg-forest', 'text-sm', 'font-semibold', 'text-white');
      this.fallbackTarget.classList.remove('mt-2', 'text-xs', 'text-forest');
    }
  }

  setError(message) {
    if (!this.hasErrorTarget) return;
    this.errorTarget.textContent = message;
    this.errorTarget.classList.toggle('hidden', !message);
  }

  cleanup() {
    clearInterval(this.ticker);
    if (this.recorder?.state === 'recording') {
      try {
        this.recorder.stop();
      } catch (_error) {
        // Déjà arrêté.
      }
    }
    this.stream?.getTracks().forEach((track) => track.stop());
    this.stream = null;
    if (this.previewUrl) URL.revokeObjectURL(this.previewUrl);
  }
}

function formatDuration(seconds) {
  return `${Math.floor(seconds / 60)}:${String(seconds % 60).padStart(2, '0')}`;
}
