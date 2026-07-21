// Simple file-backed JSON database — intentionally minimal for a 5-day hackathon MVP.
// Swap for Postgres/Firebase post-hackathon if the project continues.
const low = require('lowdb');
const FileSync = require('lowdb/adapters/FileSync');
const path = require('path');

const adapter = new FileSync(path.join(__dirname, '../../data/db.json'));
const db = low(adapter);

db.defaults({
  courseSpaces: [],   // { id, unitCode, session, title, createdBy, files: [], notes: [] }
  timetables: [],     // { id, ownerId, title, entries: [], shareCode }
  campuses: [],       // { id, name, city }
  mapLabels: []        // { id, campusId, name, lat, lng, addedBy, locked }
}).write();

module.exports = db;
