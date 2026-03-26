import React, { useEffect, useState } from 'react';

function Products() {
  const [items, setItems] = useState([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState(null);
  const [name, setName] = useState('');
  const [price, setPrice] = useState('');
  const [submitting, setSubmitting] = useState(false);

  const fetchItems = async () => {
    setLoading(true);
    setError(null);
    try {
      const res = await fetch('/api/items');
      if (!res.ok) throw new Error(`HTTP error: ${res.status}`);
      const data = await res.json();
      setItems(data);
    } catch (err) {
      setError(err.message);
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    fetchItems();
  }, []);

  const handleSubmit = async (e) => {
    e.preventDefault();
    if (!name.trim() || price === '') return;
    setSubmitting(true);
    setError(null);
    try {
      const res = await fetch('/api/items', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ name: name.trim(), price: Number(price) }),
      });
      if (!res.ok) throw new Error(`HTTP error: ${res.status}`);
      setName('');
      setPrice('');
      await fetchItems();
    } catch (err) {
      setError(err.message);
    } finally {
      setSubmitting(false);
    }
  };

  return (
    <div>
      <h2>Products</h2>

      {loading && <p>Loading...</p>}
      {error && <p style={{ color: 'red' }}>Error: {error}</p>}

      {!loading && !error && (
        <ul style={{ listStyle: 'none', padding: 0 }}>
          {items.length === 0 && <li>No products found.</li>}
          {items.map((item) => (
            <li
              key={item.id}
              style={{
                padding: '8px 12px',
                marginBottom: '8px',
                border: '1px solid #ddd',
                borderRadius: '4px',
              }}
            >
              <strong>{item.name}</strong> — ${Number(item.price).toFixed(2)}
            </li>
          ))}
        </ul>
      )}

      <h3>Add Product</h3>
      <form onSubmit={handleSubmit} style={{ display: 'flex', gap: '8px', flexWrap: 'wrap' }}>
        <input
          type="text"
          placeholder="Product name"
          value={name}
          onChange={(e) => setName(e.target.value)}
          required
          style={{ padding: '6px 10px', borderRadius: '4px', border: '1px solid #ccc' }}
        />
        <input
          type="number"
          placeholder="Price"
          value={price}
          onChange={(e) => setPrice(e.target.value)}
          required
          min="0"
          step="0.01"
          style={{ padding: '6px 10px', borderRadius: '4px', border: '1px solid #ccc', width: '100px' }}
        />
        <button
          type="submit"
          disabled={submitting}
          style={{
            padding: '6px 16px',
            backgroundColor: '#3498db',
            color: '#fff',
            border: 'none',
            borderRadius: '4px',
            cursor: submitting ? 'not-allowed' : 'pointer',
          }}
        >
          {submitting ? 'Adding...' : 'Add'}
        </button>
      </form>
    </div>
  );
}

export default Products;
