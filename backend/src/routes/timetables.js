const express = require('express');
const { nanoid, customAlphabet } = require('nanoid');
const db = require('../db');

const router = express.Router();
// short, human-typeable share codes e.g. "K7B2Q9"
const shareCodeGen = customAlphabet('ABCDEFGHJKMNPQRSTUVWXYZ23456789', 6);

router.post('/', (req, res) => {
  const { ownerId, title, entries } = req.body;
  if (!ownerId || !Array.isArray(entries)) {
    return res.status(400).json({ error: 'ownerId and entries[] are required' });
  }
  const timetable = {
    id: nanoid(),
    ownerId,
    title: title || 'My Timetable',
    entries, // [{ unitCode, day, startTime, endTime, venue }]
    shareCode: shareCodeGen(),
    createdAt: new Date().toISOString()
  };
  db.get('timetables').push(timetable).write();
  res.status(201).json(timetable);
});

router.get('/share/:code', (req, res) => {
  const timetable = db.get('timetables').find({ shareCode: req.params.code.toUpperCase() }).value();
  if (!timetable) return res.status(404).json({ error: 'No timetable found for that code' });
  res.json(timetable);
});

// "Adopt as mine" — clones the entries under a new owner + new share code
router.post('/share/:code/adopt', (req, res) => {
  const { newOwnerId } = req.body;
  const source = db.get('timetables').find({ shareCode: req.params.code.toUpperCase() }).value();
  if (!source) return res.status(404).json({ error: 'No timetable found for that code' });

  const cloned = {
    id: nanoid(),
    ownerId: newOwnerId || 'unknown',
    title: source.title,
    entries: source.entries,
    shareCode: shareCodeGen(),
    adoptedFrom: source.id,
    createdAt: new Date().toISOString()
  };
  db.get('timetables').push(cloned).write();
  res.status(201).json(cloned);
});

// Simple clash detector — run before saving on the client too, but keep server-side as source of truth
router.post('/check-clashes', (req, res) => {
  const { entries } = req.body;
  const clashes = [];
  for (let i = 0; i < entries.length; i++) {
    for (let j = i + 1; j < entries.length; j++) {
      const a = entries[i], b = entries[j];
      if (a.day === b.day && a.startTime < b.endTime && b.startTime < a.endTime) {
        clashes.push([a, b]);
      }
    }
  }
  res.json({ clashes, hasClashes: clashes.length > 0 });
});

module.exports = router;
