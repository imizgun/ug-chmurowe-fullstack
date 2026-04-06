import React, { useEffect, useState } from "react";

function formatUptime(seconds) {
  const h = Math.floor(seconds / 3600);
  const m = Math.floor((seconds % 3600) / 60);
  const s = seconds % 60;
  return `${h}h ${m}m ${s}s`;
}

function Stats() {
  const [stats, setStats] = useState(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState(null);

  const fetchStats = async () => {
    setLoading(true);
    setError(null);
    try {
      const res = await fetch("/api/stats");
      if (!res.ok) throw new Error(`HTTP error: ${res.status}`);
      const data = await res.json();
      setStats(data);
      return data;
    } catch (err) {
      setError(err.message);
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    fetchStats();
    
    const interval = setInterval(() => {
      setStats(prev => {
        if (!prev) return prev;
        return {
          ...prev,
          uptime: prev.uptime + 1,
          serverTime: new Date(new Date(prev.serverTime).getTime() + 1000).toISOString(),
        };
      });
    }, 1000);
    
    return () => clearInterval(interval);
  }, []);

  return (
    <div>
      <h2>Stats</h2>

      {loading && <p>Loading...</p>}
      {error && <p style={{ color: "red" }}>Error: {error}</p>}

      {!loading && !error && stats && (
        <div
          style={{
            padding: "16px",
            border: "1px solid #ddd",
            borderRadius: "4px",
            maxWidth: "400px",
          }}
        >
          <p>
            <strong>Total products:</strong> {stats.total}
          </p>
          <p>
            <strong>Backend instance:</strong> {stats.instance}
          </p>
          <p>
            <strong>Uptime:</strong> {formatUptime(stats.uptime)}
          </p>
          <p>
            <strong>Server time:</strong> {stats.serverTime}
          </p>
          <p>
            <strong>Requests handled:</strong> {stats.requestCount}
          </p>
        </div>
      )}

      <button
        onClick={fetchStats}
        disabled={loading}
        style={{
          marginTop: "16px",
          padding: "8px 20px",
          backgroundColor: "#2ecc71",
          color: "#fff",
          border: "none",
          borderRadius: "4px",
          cursor: loading ? "not-allowed" : "pointer",
        }}
      >
        {loading ? "Refreshing..." : "Refresh"}
      </button>
    </div>
  );
}

export default Stats;
