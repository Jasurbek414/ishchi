import { Navigate } from 'react-router-dom';
import { useAuth } from '../auth/AuthContext.jsx';

export default function ProtectedRoute({ children, allowedRoles }) {
  const { status, role } = useAuth();

  if (status === 'unknown') {
    return <div className="p-10 text-center text-text-secondary">Yuklanmoqda...</div>;
  }
  if (status === 'unauthenticated') {
    return <Navigate to="/login" replace />;
  }
  if (allowedRoles && (!role || !allowedRoles.includes(role))) {
    return <Navigate to={role === 'OPERATOR' ? '/call-center' : '/'} replace />;
  }
  return children;
}
