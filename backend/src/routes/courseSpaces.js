const express = require('express');
const multer = require('multer');
const path = require('path');
const { nanoid } = require('nanoid');
const db = require('../db');

const router = express.Router();

const storage = multer.diskStorage({
  destination: (req, file, cb) => cb(null, path.join(__dirname, '../../uploads')),
  filename: (req, file, cb) => cb(null, `${nanoid(10)}-${file.originalname}`)
});
const upload = multer({ storage });

// Create a Course Space, e.g. { unitCode: "CSC301", session: "2025/2026 Harmattan", title: "..." }
router.post('/', (req, res) => {
  const { unitCode, session, title, createdBy } = req.body;
  if (!unitCode || !session) {
    return res.status(400).json({ error: 'unitCode and session are required' });
  }
  const space = {
    id: nanoid(),
    unitCode,
    session,
    title: title || unitCode,
    createdBy: createdBy || 'unknown',
    files: [],
    notes: [], // handwritten notes converted to text on-device, synced here as {id, text, imageUrl}
    createdAt: new Date().toISOString()
  };
  db.get('courseSpaces').push(space).write();
  res.status(201).json(space);
});

router.get('/', (req, res) => {
  const { unitCode } = req.query;
  let spaces = db.get('courseSpaces').value();
  if (unitCode) spaces = spaces.filter(s => s.unitCode.toLowerCase() === unitCode.toLowerCase());
  res.json(spaces);
});

router.get('/:id', (req, res) => {
  const space = db.get('courseSpaces').find({ id: req.params.id }).value();
  if (!space) return res.status(404).json({ error: 'Course Space not found' });
  res.json(space);
});

// Upload an official file (PDF/slide) to a Course Space
router.post('/:id/files', upload.single('file'), (req, res) => {
  const space = db.get('courseSpaces').find({ id: req.params.id });
  if (!space.value()) return res.status(404).json({ error: 'Course Space not found' });

  const fileMeta = {
    id: nanoid(),
    originalName: req.file.originalname,
    storedPath: `/uploads/${req.file.filename}`,
    uploadedAt: new Date().toISOString()
  };
  space.get('files').push(fileMeta).write();
  res.status(201).json(fileMeta);
});

// Sync a handwritten note that was already OCR'd on-device (Gemma vision runs on the phone —
// the server just stores the resulting text + a pointer to the original image for backup)
router.post('/:id/notes', upload.single('image'), (req, res) => {
  const space = db.get('courseSpaces').find({ id: req.params.id });
  if (!space.value()) return res.status(404).json({ error: 'Course Space not found' });

  const note = {
    id: nanoid(),
    text: req.body.text || '',
    imageUrl: req.file ? `/uploads/${req.file.filename}` : null,
    addedBy: req.body.addedBy || 'unknown',
    createdAt: new Date().toISOString()
  };
  space.get('notes').push(note).write();
  res.status(201).json(note);
});

// "Pin for offline" — returns everything the client needs to cache locally in one call
router.get('/:id/offline-manifest', (req, res) => {
  const space = db.get('courseSpaces').find({ id: req.params.id }).value();
  if (!space) return res.status(404).json({ error: 'Course Space not found' });
  res.json({
    id: space.id,
    unitCode: space.unitCode,
    session: space.session,
    files: space.files,
    notes: space.notes,
    generatedAt: new Date().toISOString()
  });
});

module.exports = router;
