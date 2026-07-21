const express = require('express');
const cors = require('cors');
const path = require('path');

const courseSpaces = require('./routes/courseSpaces');
const timetables = require('./routes/timetables');
const mapLabels = require('./routes/mapLabels');

const app = express();
app.use(cors());
app.use(express.json());
app.use('/uploads', express.static(path.join(__dirname, '../uploads')));

app.get('/health', (req, res) => res.json({ ok: true, service: 'campushub-backend' }));

app.use('/course-spaces', courseSpaces);
app.use('/timetables', timetables);
app.use('/map', mapLabels);

const PORT = process.env.PORT || 4000;
app.listen(PORT, () => console.log(`CampusHub backend listening on :${PORT}`));
