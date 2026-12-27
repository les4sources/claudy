// Les pages Rails hors de l'app interne et du site public : connexion, accès
// refusé, impressions, aperçus Lookbook. Les écrans internes sont en React
// (`inertia.tsx`), les pages des clients dans `public.js`.
import '@hotwired/turbo-rails';
import '../utils/pwa';
import '../stylesheets/application.css';
