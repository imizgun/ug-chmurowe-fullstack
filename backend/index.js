const express = require('express');
const cors = require('cors');
const { v4: uuidv4 } = require('uuid');

const app = express();
const PORT = 3001;

const INSTANCE_ID = process.env.INSTANCE_ID || process.env.HOSTNAME || uuidv4();

let items = [
  { id: uuidv4(), name: 'ABOBA 1', price: 10 },
  { id: uuidv4(), name: 'ABOBA 2', price: 25 },
  { id: uuidv4(), name: 'ABOBA 3', price: 5 },
];

app.use(cors());
app.use(express.json());

app.get('/items', (req, res) => {
  res.json(items);
});

app.post('/items', (req, res) => {
  const { name, price } = req.body;
  if (!name || price === undefined) {
    return res.status(400).json({ error: 'name and price are required' });
  }
  const newItem = { id: uuidv4(), name, price: Number(price) };
  items.push(newItem);
  res.status(201).json(newItem);
});

app.get('/stats', (req, res) => {
  res.json({ total: items.length, instance: INSTANCE_ID });
});

app.listen(PORT, () => {
  console.log(`Backend running on port ${PORT}, instance: ${INSTANCE_ID}`);
});
