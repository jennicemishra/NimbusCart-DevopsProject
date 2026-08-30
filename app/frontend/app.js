const API_BASE = "http://localhost:5000";

const addForm     = document.getElementById("add-form");
const btnSubmit   = document.getElementById("btn-submit");
const formError   = document.getElementById("form-error");
const formSuccess = document.getElementById("form-success");
const tableArea   = document.getElementById("table-area");
const inputName   = document.getElementById("input-name");
const inputPrice  = document.getElementById("input-price");
const inputStock  = document.getElementById("input-stock");

function showAlert(el, msg) {
  el.textContent = msg;
  el.style.display = "block";
  setTimeout(() => { el.style.display = "none"; }, 4000);
}

function hideAlerts() {
  formError.style.display = "none";
  formSuccess.style.display = "none";
}

function stockBadge(stock) {
  const cls = stock > 10 ? "bg-emerald-50 text-emerald-600" : "bg-red-50 text-red-600";
  return `<span class="inline-block px-2.5 py-0.5 rounded-full text-xs font-semibold ${cls}">${stock}</span>`;
}

function escapeHtml(str) {
  const d = document.createElement("div");
  d.textContent = str;
  return d.innerHTML;
}

async function loadProducts() {
  tableArea.innerHTML = '<div class="text-center py-8 text-gray-500"><div class="inline-block w-5 h-5 border-[3px] border-slate-200 border-t-indigo-600 rounded-full animate-spin mb-2"></div><br/>Loading products…</div>';

  try {
    const res = await fetch(`${API_BASE}/api/items`);
    if (!res.ok) throw new Error(`Server responded ${res.status}`);
    const items = await res.json();

    if (items.length === 0) {
      tableArea.innerHTML = `
        <div class="text-center py-10 px-4 text-gray-500 text-sm">
          <div class="text-3xl mb-2">📭</div>
          No products yet — add one above!
        </div>`;
      return;
    }

    const rows = items.map(i => `
      <tr class="hover:bg-slate-100 transition-colors">
        <td class="px-3.5 py-3 text-sm border-b border-slate-200">${i.id}</td>
        <td class="px-3.5 py-3 text-sm border-b border-slate-200">${escapeHtml(i.name)}</td>
        <td class="px-3.5 py-3 text-sm border-b border-slate-200">$${Number(i.price).toFixed(2)}</td>
        <td class="px-3.5 py-3 text-sm border-b border-slate-200">${stockBadge(i.stock)}</td>
      </tr>`).join("");

    tableArea.innerHTML = `
      <div class="overflow-x-auto">
        <table class="w-full border-collapse">
          <thead><tr>
            <th class="text-left text-[11px] font-semibold uppercase tracking-wider text-gray-500 px-3.5 py-2.5 border-b-2 border-slate-200">ID</th>
            <th class="text-left text-[11px] font-semibold uppercase tracking-wider text-gray-500 px-3.5 py-2.5 border-b-2 border-slate-200">Name</th>
            <th class="text-left text-[11px] font-semibold uppercase tracking-wider text-gray-500 px-3.5 py-2.5 border-b-2 border-slate-200">Price</th>
            <th class="text-left text-[11px] font-semibold uppercase tracking-wider text-gray-500 px-3.5 py-2.5 border-b-2 border-slate-200">Stock</th>
          </tr></thead>
          <tbody>${rows}</tbody>
        </table>
      </div>`;
  } catch (err) {
    tableArea.innerHTML = `
      <div class="text-center py-10 px-4 text-red-600 text-sm">
        <div class="text-3xl mb-2">⚠️</div>
        Failed to load products: ${escapeHtml(err.message)}
      </div>`;
  }
}

addForm.addEventListener("submit", async (e) => {
  e.preventDefault();
  hideAlerts();
  btnSubmit.disabled = true;
  btnSubmit.textContent = "Adding…";

  const payload = {
    name:  inputName.value.trim(),
    price: parseFloat(inputPrice.value),
    stock: parseInt(inputStock.value, 10),
  };

  try {
    const res = await fetch(`${API_BASE}/api/items`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify(payload),
    });

    if (!res.ok) {
      const body = await res.json().catch(() => ({}));
      throw new Error(body.error || `Server responded ${res.status}`);
    }

    const created = await res.json();
    showAlert(formSuccess, `✓ Added "${created.name}" (id: ${created.id})`);
    addForm.reset();
    await loadProducts();
  } catch (err) {
    showAlert(formError, `✗ ${err.message}`);
  } finally {
    btnSubmit.disabled = false;
    btnSubmit.textContent = "Add";
  }
});

loadProducts();
