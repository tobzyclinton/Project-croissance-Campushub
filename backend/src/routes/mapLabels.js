const express = require('express');
const { nanoid } = require('nanoid');
const db = require('../db');

const router = express.Router();

// A campus must be "unlocked" for labeling; locks automatically once dense enough (demo threshold)
const LOCK_THRESHOLD = 40; // tune per venue size; small demo zone can be much lower (e.g. 10-15)

router.post('/campuses', (req, res) => {
  const { name, city } = req.body;
  if (!name) return res.status(400).json({ error: 'name is required' });
  const campus = { id: nanoid(), name, city: city || '', labelingLocked: false, createdAt: new Date().toISOString() };
  db.get('campuses').push(campus).write();
  res.status(201).json(campus);
});

router.get('/campuses', (req, res) => {
  res.json(db.get('campuses').value());
});

router.post('/campuses/:id/labels', (req, res) => {
  const campus = db.get('campuses').find({ id: req.params.id }).value();
  if (!campus) return res.status(404).json({ error: 'Campus not found' });
  if (campus.labelingLocked) {
    return res.status(423).json({ error: 'Labeling is closed for this campus — coverage threshold reached' });
  }
  const { name, lat, lng, addedBy } = req.body;
  if (!name || lat === undefined || lng === undefined) {
    return res.status(400).json({ error: 'name, lat, lng are required' });
  }
  const label = { id: nanoid(), campusId: campus.id, name, lat, lng, addedBy: addedBy || 'unknown', createdAt: new Date().toISOString() };
  db.get('mapLabels').push(label).write();

  // Auto-lock once dense enough
  const count = db.get('mapLabels').filter({ campusId: campus.id }).value().length;
  if (count >= LOCK_THRESHOLD) {
    db.get('campuses').find({ id: campus.id }).assign({ labelingLocked: true }).write();
  }
  res.status(201).json(label);
});

// Offline map manifest: everything the app needs to cache for fully offline navigation of a campus
router.get('/campuses/:id/offline-manifest', (req, res) => {
  const campus = db.get('campuses').find({ id: req.params.id }).value();
  if (!campus) return res.status(404).json({ error: 'Campus not found' });
  const labels = db.get('mapLabels').filter({ campusId: campus.id }).value();
  res.json({ campus, labels, generatedAt: new Date().toISOString() });
});

// Basic search — the mobile app should prefer on-device Gemma fuzzy/semantic matching over this;
// this endpoint is the online fallback / seed for that matching.
router.get('/campuses/:id/search', (req, res) => {
  const { q } = req.query;
  const labels = db.get('mapLabels').filter({ campusId: req.params.id }).value();
  const results = q
    ? labels.filter(l => l.name.toLowerCase().includes(q.toLowerCase()))
    : labels;
  res.json(results);
});

module.exports = router;
