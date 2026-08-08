const app = document.getElementById('app');
const nav = document.getElementById('module-nav');
const content = document.getElementById('content-scroll');
const pageTitle = document.getElementById('page-title');
const auditNav = document.getElementById('audit-nav');
const toast = document.getElementById('toast');

let snapshot = null;
let selected = 'status';
let toastTimer = null;
let uiVisible = false;

const resourceName = typeof GetParentResourceName === 'function' ? GetParentResourceName() : 'dex_smallresources';

function setUiVisible(visible) {
    uiVisible = Boolean(visible);
    document.body.classList.toggle('ui-open', uiVisible);
    document.body.classList.toggle('ui-closed', !uiVisible);
    app.classList.toggle('hidden', !uiVisible);
    app.setAttribute('aria-hidden', uiVisible ? 'false' : 'true');
}

async function nui(endpoint, payload = {}) {
    const response = await fetch(`https://${resourceName}/${endpoint}`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json; charset=UTF-8' },
        body: JSON.stringify(payload)
    });

    if (!response.ok) {
        throw new Error(`NUI request failed (${response.status})`);
    }

    return response.json();
}

function replaceAllText(value, search, replacement) {
    return String(value).split(search).join(replacement);
}

function escapeHtml(value) {
    return String(value == null ? '' : value)
        .replace(/&/g, '&amp;')
        .replace(/</g, '&lt;')
        .replace(/>/g, '&gt;')
        .replace(/"/g, '&quot;')
        .replace(/'/g, '&#039;');
}

function showToast(message, type = '') {
    toast.textContent = message;
    toast.className = `toast show ${type}`;
    clearTimeout(toastTimer);
    toastTimer = setTimeout(() => { toast.className = 'toast'; }, 3200);
}

function validateSnapshot(value) {
    if (!value || typeof value !== 'object') throw new Error('Missing admin snapshot');
    if (!value.schemas || typeof value.schemas !== 'object') throw new Error('Missing module schemas');
    if (!value.modules || typeof value.modules !== 'object') throw new Error('Missing module runtime state');
    if (Object.keys(value.schemas).length === 0) throw new Error('No module schemas available');
    return value;
}

function getPath(root, path) {
    return path.split('.').reduce((value, key) => value && value[key], root);
}

function setPath(root, path, value) {
    const parts = path.split('.');
    let cursor = root;
    parts.slice(0, -1).forEach((part) => {
        if (!cursor[part] || typeof cursor[part] !== 'object') cursor[part] = {};
        cursor = cursor[part];
    });
    cursor[parts[parts.length - 1]] = value;
}

function clone(value) {
    return JSON.parse(JSON.stringify(value));
}

function defaultsFromSchema(schema) {
    const result = {};
    schema.fields.forEach((field) => setPath(result, field.path, clone(field.default)));
    return result;
}

function statusClass(runtime) {
    if (runtime && runtime.effective) return 'online';
    if (runtime && runtime.enabled) return 'suspended';
    return '';
}

function runtimeLabel(runtime) {
    if (runtime && runtime.effective) return ['LIVE', 'live'];
    if (runtime && runtime.enabled) return ['SUSPENDED', 'paused'];
    return ['DISABLED', 'off'];
}

function findFieldElement(path) {
    const fields = content.querySelectorAll('[data-field]');
    for (const element of fields) {
        if (element.dataset.field === path) return element;
    }
    return null;
}

function renderNav() {
    if (!snapshot) return;
    const schemas = snapshot.schemas || {};
    nav.innerHTML = Object.keys(schemas).sort((a, b) => {
        const priority = { status: 0, stress: 1 };
        return (priority[a] == null ? 99 : priority[a]) - (priority[b] == null ? 99 : priority[b]);
    }).map((key) => {
        const schema = schemas[key];
        const runtime = snapshot.modules ? snapshot.modules[key] : null;
        return `
            <button class="nav-item ${selected === key ? 'active' : ''}" type="button" data-module="${escapeHtml(key)}">
                <div class="nav-row">
                    <span class="nav-name">${escapeHtml(schema.label)}</span>
                    <span class="dot ${statusClass(runtime)}"></span>
                </div>
            </button>
        `;
    }).join('');

    nav.querySelectorAll('[data-module]').forEach((button) => {
        button.addEventListener('click', () => {
            selected = button.dataset.module;
            auditNav.classList.remove('active');
            render();
        });
    });
    auditNav.classList.toggle('active', selected === '__audit');
}

function fieldControl(field, value) {
    const path = escapeHtml(field.path);
    if (field.type === 'boolean') {
        return `<label class="switch"><input data-field="${path}" data-type="boolean" type="checkbox" ${value ? 'checked' : ''}><span class="slider"></span></label>`;
    }

    if (field.type === 'enum') {
        return `<div class="input-wrap"><select data-field="${path}" data-type="enum">${(field.options || []).map((option) => `<option value="${escapeHtml(option)}" ${value === option ? 'selected' : ''}>${escapeHtml(option)}</option>`).join('')}</select></div>`;
    }

    if (field.type === 'json') {
        return `<textarea class="json-input" data-field="${path}" data-type="json">${escapeHtml(JSON.stringify(value, null, 2))}</textarea>`;
    }

    return `<div class="input-wrap"><input data-field="${path}" data-type="${escapeHtml(field.type)}" type="number" value="${escapeHtml(value)}" ${field.min != null ? `min="${field.min}"` : ''} ${field.max != null ? `max="${field.max}"` : ''} ${field.step != null ? `step="${field.step}"` : ''}>${field.suffix ? `<span class="suffix">${escapeHtml(field.suffix)}</span>` : ''}</div>`;
}

function renderModule(moduleKey) {
    const schema = snapshot.schemas[moduleKey];
    const runtime = snapshot.modules[moduleKey];
    if (!schema || !runtime) throw new Error(`Module data unavailable: ${moduleKey}`);
    pageTitle.textContent = schema.label;

    const [runtimeText, runtimeClass] = runtimeLabel(runtime);
    const grouped = new Map();
    (schema.fields || []).forEach((field) => {
        if (!grouped.has(field.section)) grouped.set(field.section, []);
        grouped.get(field.section).push(field);
    });

    content.innerHTML = `
        <section class="module-hero">
            <div class="hero-copy">
                <h2>${escapeHtml(schema.label)}</h2>
                <p>${escapeHtml(schema.description)}</p>
                <div class="badges">
                    <span class="badge ${runtimeClass}">${runtimeText}</span>
                    <span class="badge revision">Revision ${escapeHtml(runtime.revision)}</span>
                    ${runtime.reason && runtime.reason !== 'disabled' ? `<span class="badge paused">${escapeHtml(replaceAllText(runtime.reason, '_', ' '))}</span>` : ''}
                </div>
            </div>
            <div class="master-toggle">
                <span class="master-toggle-label">Database state</span>
                <label class="switch"><input id="module-enabled" type="checkbox" ${runtime.enabled ? 'checked' : ''}><span class="slider"></span></label>
            </div>
        </section>

        ${Array.from(grouped.entries()).map(([sectionName, fields]) => `
            <section class="section">
                <div class="section-title">${escapeHtml(sectionName)}</div>
                ${fields.map((field) => {
                    const value = getPath(runtime.config, field.path);
                    return `<div class="field">
                        <div class="field-copy"><strong>${escapeHtml(field.label)}</strong>${field.description ? `<span>${escapeHtml(field.description)}</span>` : ''}</div>
                        <div class="control">${fieldControl(field, value)}</div>
                    </div>`;
                }).join('')}
            </section>
        `).join('')}

        <div class="actions">
            <div class="action-note">Changes are validated, persisted to MySQL, audited, then live-applied.</div>
            <div class="action-buttons">
                <button id="reset-btn" class="btn" type="button">Reset defaults</button>
                <button id="save-btn" class="btn primary" type="button">Save changes</button>
            </div>
        </div>
    `;

    document.getElementById('reset-btn').addEventListener('click', () => {
        const defaults = defaultsFromSchema(schema);
        schema.fields.forEach((field) => {
            const element = findFieldElement(field.path);
            const value = getPath(defaults, field.path);
            if (!element) return;
            if (field.type === 'boolean') element.checked = Boolean(value);
            else if (field.type === 'json') element.value = JSON.stringify(value, null, 2);
            else element.value = value;
        });
        showToast('Defaults loaded into the form. Save to apply them.');
    });

    document.getElementById('save-btn').addEventListener('click', () => saveModule(moduleKey));
}

async function saveModule(moduleKey) {
    const schema = snapshot.schemas[moduleKey];
    const runtime = snapshot.modules[moduleKey];
    const config = {};

    try {
        schema.fields.forEach((field) => {
            const element = findFieldElement(field.path);
            if (!element) throw new Error(`Missing field ${field.path}`);
            let value;
            if (field.type === 'boolean') value = element.checked;
            else if (field.type === 'json') value = JSON.parse(element.value || '{}');
            else if (field.type === 'integer') value = Math.round(Number(element.value));
            else if (field.type === 'number') value = Number(element.value);
            else value = element.value;
            if ((field.type === 'integer' || field.type === 'number') && !Number.isFinite(value)) throw new Error(`${field.label} must be a valid number`);
            setPath(config, field.path, value);
        });
    } catch (error) {
        showToast(error.message, 'error');
        return;
    }

    const saveButton = document.getElementById('save-btn');
    saveButton.disabled = true;
    saveButton.textContent = 'Saving…';

    try {
        const response = await nui('saveModule', {
            moduleKey,
            enabled: document.getElementById('module-enabled').checked,
            revision: runtime.revision,
            config
        });

        if (!response.ok) {
            if (response.error === 'revision_conflict') showToast('Configuration changed elsewhere. Refresh and review the latest revision.', 'error');
            else if (response.errors && response.errors.length) showToast(response.errors.join(' • '), 'error');
            else showToast(`Save failed: ${response.error || 'unknown error'}`, 'error');
            return;
        }

        snapshot = validateSnapshot(response.snapshot);
        showToast('Database configuration saved and applied.', 'success');
        render();
    } catch (error) {
        showToast(`Save failed: ${error.message}`, 'error');
    } finally {
        if (saveButton && saveButton.isConnected) {
            saveButton.disabled = false;
            saveButton.textContent = 'Save changes';
        }
    }
}

function flattenChanges(oldValue, newValue, prefix = '', output = []) {
    const oldObject = oldValue && typeof oldValue === 'object' && !Array.isArray(oldValue);
    const newObject = newValue && typeof newValue === 'object' && !Array.isArray(newValue);
    if (oldObject || newObject) {
        const keys = new Set([...Object.keys(oldValue || {}), ...Object.keys(newValue || {})]);
        keys.forEach((key) => flattenChanges(
            oldValue ? oldValue[key] : undefined,
            newValue ? newValue[key] : undefined,
            prefix ? `${prefix}.${key}` : key,
            output
        ));
        return output;
    }
    if (JSON.stringify(oldValue) !== JSON.stringify(newValue)) output.push(prefix || 'config');
    return output;
}

function renderAudit() {
    pageTitle.textContent = 'Audit Log';
    const rows = snapshot.audit || [];
    content.innerHTML = rows.length ? `<div class="audit-list">${rows.map((row) => {
        const changes = flattenChanges(row.old_config || {}, row.new_config || {}).slice(0, 8);
        if (Boolean(row.old_enabled) !== Boolean(row.new_enabled)) changes.unshift(`enabled ${Boolean(row.old_enabled)} → ${Boolean(row.new_enabled)}`);
        return `<article class="audit-card">
            <div class="audit-head"><span class="audit-module">${escapeHtml(row.module_key)}</span><span class="audit-time">${escapeHtml(row.created_at)}</span></div>
            <div class="audit-user">${escapeHtml(row.changed_by || 'unknown')}</div>
            <div class="audit-change">${changes.length ? changes.map((item) => `<span class="change-pill">${escapeHtml(item)}</span>`).join('') : '<span class="change-pill">No field diff</span>'}</div>
        </article>`;
    }).join('')}</div>` : '<div class="empty">No configuration changes have been audited yet.</div>';
}

function render() {
    if (!snapshot) return;
    renderNav();
    if (selected === '__audit') renderAudit();
    else renderModule(selected);
}

async function refresh() {
    try {
        const response = await nui('refresh');
        if (!response.ok) return showToast(`Refresh failed: ${response.error}`, 'error');
        snapshot = validateSnapshot(response.snapshot);
        render();
        showToast('Configuration refreshed.', 'success');
    } catch (error) {
        showToast(`Refresh failed: ${error.message}`, 'error');
    }
}

function failClosed(error) {
    console.error('[dex_smallresources] NUI render failed:', error);
    setUiVisible(false);
    snapshot = null;
    nui('close').catch((closeError) => console.error('[dex_smallresources] Failed to release NUI focus:', closeError));
}

window.addEventListener('message', (event) => {
    const message = event.data || {};

    if (message.action === 'open') {
        try {
            const nextSnapshot = validateSnapshot(message.snapshot);
            snapshot = nextSnapshot;
            if (!snapshot.schemas[selected]) selected = Object.keys(snapshot.schemas)[0] || 'status';

            // Render while still hidden. The panel only becomes visible after a
            // complete successful render so JS errors cannot leave a blank overlay.
            setUiVisible(false);
            render();
            setUiVisible(true);
        } catch (error) {
            failClosed(error);
        }
        return;
    }

    if (message.action === 'close') {
        setUiVisible(false);
        return;
    }

    if (message.action === 'runtime' && snapshot && message.modules && typeof message.modules === 'object') {
        snapshot.modules = message.modules;
        try {
            renderNav();
        } catch (error) {
            failClosed(error);
        }
    }
});

document.getElementById('close-btn').addEventListener('click', () => {
    setUiVisible(false);
    nui('close').catch((error) => console.error('[dex_smallresources] Close request failed:', error));
});

document.getElementById('refresh-btn').addEventListener('click', refresh);
auditNav.addEventListener('click', () => { selected = '__audit'; render(); });

document.addEventListener('keydown', (event) => {
    if (event.key === 'Escape' && uiVisible) {
        setUiVisible(false);
        nui('close').catch((error) => console.error('[dex_smallresources] Close request failed:', error));
    }
});

function boot() {
    // Hard default: the CEF document starts completely transparent and inert.
    setUiVisible(false);

    nui('nuiReady')
        .catch((error) => console.error('[dex_smallresources] NUI readiness handshake failed:', error));
}

if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', boot, { once: true });
} else {
    boot();
}
