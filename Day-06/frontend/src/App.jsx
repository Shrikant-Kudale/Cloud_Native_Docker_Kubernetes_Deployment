import { useEffect, useState } from "react";

export default function App() {
  const [tasks, setTasks] = useState([]);
  const [title, setTitle] = useState("");

  const load = () => fetch("/api/tasks").then((r) => r.json()).then(setTasks).catch(console.error);
  useEffect(() => { load(); }, []);

  const add = async () => {
    if (!title.trim()) return;
    await fetch("/api/tasks", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ title }),
    });
    setTitle("");
    load();
  };

  const complete = async (id) => {
    await fetch(`/api/tasks/${id}/complete`, { method: "POST" });
    setTimeout(load, 500);
  };

  return (
    <main style={{ fontFamily: "system-ui", maxWidth: 480, margin: "2rem auto" }}>
      <h1>Task Board</h1>
      <input value={title} onChange={(e) => setTitle(e.target.value)} placeholder="New task" />
      <button onClick={add}>Add</button>
      <ul>
        {tasks.map((t) => (
          <li key={t.id}>
            {t.done ? "✅" : "⬜"} {t.title}
            {!t.done && <button onClick={() => complete(t.id)}>Done</button>}
          </li>
        ))}
      </ul>
    </main>
  );
}
