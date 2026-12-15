export default function ProgressBar({ value = 0, color = 'primary', label }) {
  const progress = Math.max(0, Math.min(100, Number(value) || 0))
  return <div className="progress-wrap">
    {label && <div className="progress-label"><span>{label}</span><strong>{progress}%</strong></div>}
    <div className="progress-track"><div className={`progress-fill ${color}`} style={{ width: `${progress}%` }} /></div>
  </div>
}
