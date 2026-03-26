import React, { useEffect, useState } from 'react';

function Stats() {
  const [stats, setStats] = useState(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState(null);

  const fetchStats = async () => {
    setLoading(true);
    setError(null);
    try {
      const res = await fetch('/api/stats');
      if (!res.ok) throw new Error(`HTTP error: ${res.status}`);
      const data = await res.json();
      setStats(data);
    } catch (err) {
      setError(err.message);
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    fetchStats();
  }, []);

  return (
    <div>
      <h2>Stats</h2>

      {loading && <p>Loading...</p>}
      {error && <p style={{ color: 'red' }}>Error: {error}</p>}

      {!loading && !error && stats && (
        <div
          style={{
            padding: '16px',
            border: '1px solid #ddd',
            borderRadius: '4px',
            maxWidth: '400px',
          }}
        >
          <p><strong>Total products:</strong> {stats.total}</p>
          <p><strong>Backend instance:</strong> {stats.instance}</p>
        </div>
      )}

      <button
        onClick={fetchStats}
        disabled={loading}
        style={{
          marginTop: '16px',
          padding: '8px 20px',
          backgroundColor: '#2ecc71',
          color: '#fff',
          border: 'none',
          borderRadius: '4px',
          cursor: loading ? 'not-allowed' : 'pointer',
        }}
      >
        {loading ? 'Refreshing...' : 'Refresh'}
      </button>
    </div>
  );
}

export default Stats;
