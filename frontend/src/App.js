import React from 'react';
import { Routes, Route, NavLink } from 'react-router-dom';
import Home from './pages/Home';
import Products from './pages/Products';
import Stats from './pages/Stats';

const navStyle = {
  display: 'flex',
  gap: '16px',
  padding: '12px 24px',
  backgroundColor: '#2c3e50',
  alignItems: 'center',
};

const linkStyle = {
  color: '#ecf0f1',
  textDecoration: 'none',
  fontSize: '16px',
  padding: '6px 12px',
  borderRadius: '4px',
  transition: 'background-color 0.2s',
};

const activeLinkStyle = {
  ...linkStyle,
  backgroundColor: '#3498db',
};

function App() {
  return (
    <div>
      <nav style={navStyle}>
        <NavLink
          to="/"
          end
          style={({ isActive }) => (isActive ? activeLinkStyle : linkStyle)}
        >
          Home
        </NavLink>
        <NavLink
          to="/products"
          style={({ isActive }) => (isActive ? activeLinkStyle : linkStyle)}
        >
          Products
        </NavLink>
        <NavLink
          to="/stats"
          style={({ isActive }) => (isActive ? activeLinkStyle : linkStyle)}
        >
          Stats
        </NavLink>
      </nav>
      <main style={{ padding: '24px' }}>
        <Routes>
          <Route path="/" element={<Home />} />
          <Route path="/products" element={<Products />} />
          <Route path="/stats" element={<Stats />} />
        </Routes>
      </main>
    </div>
  );
}

export default App;
