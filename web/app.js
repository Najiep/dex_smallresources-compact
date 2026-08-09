const app = document.getElementById('app');
const nav = document.getElementById('module-nav');
const content = document.getElementById('content-scroll');
const pageTitle = document.getElementById('page-title');
const auditNav = document.getElementById('audit-nav');
const toast = document.getElementById('toast');

let snapshot = null;
function readStorage(key, fallback) {
    try {
        const value = localStorage.getItem(key);
        return value == null ? fallback : JSON.parse(value);
    } catch (_) {
        return fallback;
    }
}

function writeStorage(key, value) {
    try { localStorage.setItem(key, JSON.stringify(value)); } catch (_) {}
}

let selected = readStorage('dex:selected', 'status');
let collapsedGroups = readStorage('dex:collapsedGroups', {});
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

    if (!response.ok) throw new Error(`NUI request failed (${response.status})`);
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

function sectionId(name) {
    return `section-${String(name).toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '')}`;
}

function findFieldElement(path) {
    const fields = content.querySelectorAll('[data-field]');
    for (const element of fields) {
        if (element.dataset.field === path) return element;
    }
    return null;
}

function schemaOrder(key, schema) {
    const ui = schema && schema.ui || {};
    return Number.isFinite(Number(ui.order)) ? Number(ui.order) : 999;
}

function selectPage(key) {
    selected = key;
    writeStorage('dex:selected', selected);
    auditNav.classList.remove('active');
    render();
}

function groupStatus(moduleKeys) {
    let enabled = 0;
    let effective = 0;
    moduleKeys.forEach((key) => {
        const runtime = snapshot.modules && snapshot.modules[key];
        if (runtime && runtime.enabled) enabled += 1;
        if (runtime && runtime.effective) effective += 1;
    });

    return {
        enabled,
        effective,
        total: moduleKeys.length,
        className: effective === moduleKeys.length && moduleKeys.length > 0 ? 'online' : (enabled > 0 ? 'suspended' : '')
    };
}

function renderNav() {
    if (!snapshot) return;
    const schemas = snapshot.schemas || {};
    const ungrouped = [];
    const groups = new Map();

    Object.keys(schemas).forEach((key) => {
        const schema = schemas[key] || {};
        const ui = schema.ui || {};
        if (!ui.group) {
            ungrouped.push(key);
            return;
        }

        if (!groups.has(ui.group)) {
            groups.set(ui.group, {
                key: ui.group,
                label: ui.groupLabel || ui.group,
                order: Number.isFinite(Number(ui.groupOrder)) ? Number(ui.groupOrder) : 999,
                modules: []
            });
        }
        groups.get(ui.group).modules.push(key);
    });

    ungrouped.sort((a, b) => {
        const orderDiff = schemaOrder(a, schemas[a]) - schemaOrder(b, schemas[b]);
        return orderDiff || String(schemas[a]?.label || a).localeCompare(String(schemas[b]?.label || b));
    });

    const navBlocks = ungrouped.map((key) => ({ type: 'module', order: schemaOrder(key, schemas[key]), key }));
    groups.forEach((group) => navBlocks.push({ type: 'group', order: group.order, group }));
    navBlocks.sort((a, b) => a.order - b.order);

    nav.innerHTML = navBlocks.map((block) => {
        if (block.type === 'module') {
            const key = block.key;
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
        }

        const group = block.group;
        group.modules.sort((a, b) => {
            const orderDiff = schemaOrder(a, schemas[a]) - schemaOrder(b, schemas[b]);
            return orderDiff || String(schemas[a]?.label || a).localeCompare(String(schemas[b]?.label || b));
        });
        const summaryKey = `__group:${group.key}`;
        const collapsed = collapsedGroups[group.key] === true;
        const aggregate = groupStatus(group.modules);

        return `
            <div class="nav-group ${collapsed ? 'collapsed' : ''}">
                <div class="nav-group-row ${selected === summaryKey ? 'active' : ''}">
                    <button class="nav-group-main" type="button" data-group-summary="${escapeHtml(group.key)}">
                        <span class="nav-name">${escapeHtml(group.label)}</span>
                        <span class="nav-group-count">${aggregate.enabled}/${aggregate.total}</span>
                        <span class="dot ${aggregate.className}"></span>
                    </button>
                    <button class="nav-group-toggle" type="button" data-group-toggle="${escapeHtml(group.key)}" aria-label="Toggle ${escapeHtml(group.label)}">${collapsed ? '›' : '⌄'}</button>
                </div>
                <div class="nav-group-children">
                    ${group.modules.map((key) => {
                        const schema = schemas[key];
                        const runtime = snapshot.modules ? snapshot.modules[key] : null;
                        const shortLabel = schema.ui && schema.ui.shortLabel || schema.label;
                        return `
                            <button class="nav-item nav-child ${selected === key ? 'active' : ''}" type="button" data-module="${escapeHtml(key)}">
                                <div class="nav-row">
                                    <span class="nav-name">${escapeHtml(shortLabel)}</span>
                                    <span class="dot ${statusClass(runtime)}"></span>
                                </div>
                            </button>
                        `;
                    }).join('')}
                </div>
            </div>
        `;
    }).join('');

    nav.querySelectorAll('[data-module]').forEach((button) => {
        button.addEventListener('click', () => selectPage(button.dataset.module));
    });

    nav.querySelectorAll('[data-group-summary]').forEach((button) => {
        button.addEventListener('click', () => selectPage(`__group:${button.dataset.groupSummary}`));
    });

    nav.querySelectorAll('[data-group-toggle]').forEach((button) => {
        button.addEventListener('click', (event) => {
            event.stopPropagation();
            const key = button.dataset.groupToggle;
            collapsedGroups[key] = !collapsedGroups[key];
            writeStorage('dex:collapsedGroups', collapsedGroups);
            renderNav();
        });
    });

    auditNav.classList.toggle('active', selected === '__audit');
}

function tagEditorControl(field, value, path) {
    const values = Array.isArray(value) ? value : [];
    const placeholder = field.validator === 'scenarioNames' ? 'Scenario name' : (field.validator === 'pickupNames' ? 'PICKUP_WEAPON_PISTOL' : 'Numeric ID');
    return `
        <div class="tag-editor" data-tag-editor="${path}" data-validator="${escapeHtml(field.validator || '')}">
            <div class="tag-list"></div>
            <div class="tag-entry-row">
                <input class="tag-entry" type="text" placeholder="${placeholder}" autocomplete="off">
                <button class="tag-add" type="button">Add</button>
            </div>
            <textarea class="tag-editor-value" data-field="${path}" data-type="json">${escapeHtml(JSON.stringify(values))}</textarea>
        </div>
    `;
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
        if (field.uiControl === 'tags') return tagEditorControl(field, value, path);
        return `<textarea class="json-input" spellcheck="false" data-field="${path}" data-type="json">${escapeHtml(JSON.stringify(value, null, 2))}</textarea>`;
    }

    if (field.type === 'text') {
        return `<div class="input-wrap"><input data-field="${path}" data-type="text" type="text" value="${escapeHtml(value)}" autocomplete="off"></div>`;
    }

    if (field.uiControl === 'range') {
        return `<div class="range-control">
            <input class="range-slider" data-range-field="${path}" type="range" value="${escapeHtml(value)}" ${field.min != null ? `min="${field.min}"` : ''} ${field.max != null ? `max="${field.max}"` : ''} ${field.step != null ? `step="${field.step}"` : ''}>
            <div class="input-wrap range-number"><input data-field="${path}" data-type="${escapeHtml(field.type)}" type="number" value="${escapeHtml(value)}" ${field.min != null ? `min="${field.min}"` : ''} ${field.max != null ? `max="${field.max}"` : ''} ${field.step != null ? `step="${field.step}"` : ''}>${field.suffix ? `<span class="suffix">${escapeHtml(field.suffix)}</span>` : ''}</div>
        </div>`;
    }

    return `<div class="input-wrap"><input data-field="${path}" data-type="${escapeHtml(field.type)}" type="number" value="${escapeHtml(value)}" ${field.min != null ? `min="${field.min}"` : ''} ${field.max != null ? `max="${field.max}"` : ''} ${field.step != null ? `step="${field.step}"` : ''}>${field.suffix ? `<span class="suffix">${escapeHtml(field.suffix)}</span>` : ''}</div>`;
}

function parseTagEditor(editor) {
    const field = editor.querySelector('[data-field]');
    if (!field) return [];
    try {
        const value = JSON.parse(field.value || '[]');
        return Array.isArray(value) ? value : [];
    } catch (_) {
        return [];
    }
}

function normalizeTagValue(validator, raw) {
    if (validator === 'scenarioNames') {
        const value = String(raw || '').trim();
        if (!value || value.length > 96 || /[\r\n\0]/.test(value)) throw new Error('Scenario name must be one line up to 96 characters.');
        return value;
    }

    if (validator === 'pickupNames') {
        const value = String(raw || '').trim().toUpperCase();
        if (!value || value.length > 96 || /[\r\n\0]/.test(value)) throw new Error('Pickup name must be one line up to 96 characters.');
        if (!/^PICKUP_[A-Z0-9_]+$/.test(value)) throw new Error('Use a GTA pickup name such as PICKUP_WEAPON_PISTOL.');
        return value;
    }

    const number = Number(raw);
    const maximum = validator === 'hudComponents' ? 22 : 360;
    if (!Number.isInteger(number) || number < 0 || number > maximum) throw new Error(`ID must be an integer from 0 to ${maximum}.`);
    if (validator === 'hudComponents' && number === 14) throw new Error('HUD component 14 belongs to Reticle.');
    return number;
}

function renderTagEditor(editor) {
    const values = parseTagEditor(editor);
    const list = editor.querySelector('.tag-list');
    if (!list) return;
    list.innerHTML = values.length ? values.map((value, index) => `
        <span class="tag-pill"><span>${escapeHtml(value)}</span><button type="button" data-tag-remove="${index}" aria-label="Remove ${escapeHtml(value)}">×</button></span>
    `).join('') : '<span class="tag-empty">No entries</span>';

    list.querySelectorAll('[data-tag-remove]').forEach((button) => {
        button.addEventListener('click', () => {
            const next = parseTagEditor(editor);
            next.splice(Number(button.dataset.tagRemove), 1);
            editor.querySelector('[data-field]').value = JSON.stringify(next);
            renderTagEditor(editor);
            if (selected && !selected.startsWith('__')) updateDirtyState(selected);
        });
    });
}

function initializeEnhancedControls(moduleKey) {
    content.querySelectorAll('[data-tag-editor]').forEach((editor) => {
        renderTagEditor(editor);
        const input = editor.querySelector('.tag-entry');
        const add = editor.querySelector('.tag-add');
        const commit = () => {
            try {
                const value = normalizeTagValue(editor.dataset.validator, input.value);
                const values = parseTagEditor(editor);
                const duplicate = values.some((item) => String(item) === String(value));
                const limit = editor.dataset.validator === 'hudComponents' ? 32 : (editor.dataset.validator === 'controlIds' ? 96 : (editor.dataset.validator === 'pickupNames' ? 128 : 64));
                if (!duplicate && values.length >= limit) throw new Error(`This list supports up to ${limit} entries.`);
                if (!duplicate) values.push(value);
                editor.querySelector('[data-field]').value = JSON.stringify(values);
                input.value = '';
                renderTagEditor(editor);
                updateDirtyState(moduleKey);
            } catch (error) {
                showToast(error.message, 'error');
            }
        };
        add.addEventListener('click', commit);
        input.addEventListener('keydown', (event) => {
            if (event.key === 'Enter') {
                event.preventDefault();
                commit();
            }
        });
    });

    content.querySelectorAll('[data-range-field]').forEach((range) => {
        const target = findFieldElement(range.dataset.rangeField);
        if (!target) return;
        range.addEventListener('input', () => {
            target.value = range.value;
            updateDirtyState(moduleKey);
        });
        target.addEventListener('input', () => { range.value = target.value; });
    });
}

function readModuleForm(moduleKey) {
    const schema = snapshot.schemas[moduleKey];
    const config = {};

    schema.fields.forEach((field) => {
        const element = findFieldElement(field.path);
        if (!element) throw new Error(`Missing field ${field.path}`);

        let value;
        if (field.type === 'boolean') value = element.checked;
        else if (field.type === 'json') value = JSON.parse(element.value || '{}');
        else if (field.type === 'integer') value = Math.round(Number(element.value));
        else if (field.type === 'number') value = Number(element.value);
        else value = element.value;

        if ((field.type === 'integer' || field.type === 'number') && !Number.isFinite(value)) {
            throw new Error(`${field.label} must be a valid number`);
        }
        setPath(config, field.path, value);
    });

    const enabledElement = document.getElementById('module-enabled');
    return { enabled: enabledElement ? enabledElement.checked : false, config };
}

function updateDirtyState(moduleKey) {
    if (!snapshot || selected !== moduleKey) return;
    const runtime = snapshot.modules[moduleKey];
    const saveButton = document.getElementById('save-btn');
    const note = document.getElementById('dirty-note');
    if (!runtime || !saveButton || !note) return;

    try {
        const candidate = readModuleForm(moduleKey);
        const dirty = candidate.enabled !== runtime.enabled || JSON.stringify(candidate.config) !== JSON.stringify(runtime.config);
        saveButton.disabled = !dirty;
        note.textContent = dirty
            ? 'Unsaved changes — Save will validate, persist to MySQL, audit, then live-apply.'
            : 'No unsaved changes. Current values match the database revision.';
        note.classList.toggle('dirty', dirty);
        note.classList.remove('invalid');
    } catch (error) {
        saveButton.disabled = false;
        note.textContent = `Form needs attention: ${error.message}`;
        note.classList.add('invalid');
        note.classList.remove('dirty');
    }
}

function getTabModel(schema, sectionEntries) {
    const tabs = Array.isArray(schema.tabs) ? schema.tabs.filter((tab) => tab && tab.key && tab.label) : [];
    if (!tabs.length) {
        return {
            tabs: [{ key: 'all', label: 'Configuration', sections: sectionEntries.map(([name]) => name) }],
            sectionToTab: Object.fromEntries(sectionEntries.map(([name]) => [name, 'all']))
        };
    }

    const sectionToTab = {};
    tabs.forEach((tab) => (tab.sections || []).forEach((sectionName) => { sectionToTab[sectionName] = tab.key; }));
    sectionEntries.forEach(([sectionName]) => {
        if (!sectionToTab[sectionName]) sectionToTab[sectionName] = tabs[0].key;
    });
    return { tabs, sectionToTab };
}

function activateModuleTab(moduleKey, tabKey) {
    const tabButtons = content.querySelectorAll('[data-config-tab]');
    tabButtons.forEach((button) => button.classList.toggle('active', button.dataset.configTab === tabKey));

    content.querySelectorAll('[data-tab-key]').forEach((element) => {
        element.classList.toggle('tab-hidden', element.dataset.tabKey !== tabKey);
    });

    const activeTab = tabButtons.length ? tabKey : null;
    if (activeTab) content.dataset.activeTab = activeTab;
    content.scrollTop = 0;
}

function renderModule(moduleKey) {
    const schema = snapshot.schemas[moduleKey];
    const runtime = snapshot.modules[moduleKey];
    if (!schema || !runtime) throw new Error(`Module data unavailable: ${moduleKey}`);
    pageTitle.textContent = schema.ui && schema.ui.groupLabel ? `${schema.ui.groupLabel} / ${schema.ui.shortLabel || schema.label}` : schema.label;

    const [runtimeText, runtimeClass] = runtimeLabel(runtime);
    const grouped = new Map();
    (schema.fields || []).forEach((field) => {
        if (!grouped.has(field.section)) grouped.set(field.section, []);
        grouped.get(field.section).push(field);
    });

    const sectionEntries = Array.from(grouped.entries());
    const notes = Array.isArray(schema.notes) ? schema.notes : [];
    const tabModel = getTabModel(schema, sectionEntries);
    const activeTab = tabModel.tabs.some((tab) => tab.key === content.dataset.activeTab)
        ? content.dataset.activeTab
        : tabModel.tabs[0].key;

    content.innerHTML = `
        <section class="module-hero">
            <div class="hero-copy">
                <h2>${escapeHtml(schema.ui?.shortLabel || schema.label)}</h2>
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

        ${notes.length ? `<div class="module-notes">${notes.map((note) => `
            <article class="note-card">
                <strong>${escapeHtml(note.title)}</strong>
                <span>${escapeHtml(note.text)}</span>
            </article>
        `).join('')}</div>` : ''}

        ${tabModel.tabs.length > 1 ? `<nav class="module-tabs" aria-label="Module configuration pages">${tabModel.tabs.map((tab) => `
            <button type="button" class="module-tab ${tab.key === activeTab ? 'active' : ''}" data-config-tab="${escapeHtml(tab.key)}">${escapeHtml(tab.label)}</button>
        `).join('')}</nav>` : ''}

        ${sectionEntries.length > 1 ? `<nav class="section-nav" aria-label="Configuration sections">${sectionEntries.map(([sectionName]) => {
            const tabKey = tabModel.sectionToTab[sectionName];
            return `<button type="button" class="section-chip ${tabKey === activeTab ? '' : 'tab-hidden'}" data-tab-key="${escapeHtml(tabKey)}" data-section-target="${sectionId(sectionName)}">${escapeHtml(sectionName)}</button>`;
        }).join('')}</nav>` : ''}

        ${sectionEntries.map(([sectionName, fields]) => {
            const tabKey = tabModel.sectionToTab[sectionName];
            const compactSection = Array.isArray(schema.ui && schema.ui.compactSections) && schema.ui.compactSections.includes(sectionName);
            return `
            <section class="section ${compactSection ? 'compact-field-grid' : ''} ${tabKey === activeTab ? '' : 'tab-hidden'}" id="${sectionId(sectionName)}" data-tab-key="${escapeHtml(tabKey)}">
                <div class="section-title"><span>${escapeHtml(sectionName)}</span><span class="section-count">${fields.length} setting${fields.length === 1 ? '' : 's'}</span></div>
                <div class="section-fields">${fields.map((field) => {
                    const value = getPath(runtime.config, field.path);
                    return `<div class="field ${compactSection && field.type === 'boolean' ? 'compact-toggle-field' : ''}">
                        <div class="field-copy"><strong>${escapeHtml(field.label)}</strong>${field.description ? `<span>${escapeHtml(field.description)}</span>` : ''}</div>
                        <div class="control">${fieldControl(field, value)}</div>
                    </div>`;
                }).join('')}</div>
            </section>`;
        }).join('')}

        <div class="actions">
            <div id="dirty-note" class="action-note">No unsaved changes. Current values match the database revision.</div>
            <div class="action-buttons">
                <button id="reset-btn" class="btn" type="button">Reset defaults</button>
                <button id="save-btn" class="btn primary" type="button" disabled>Save & apply</button>
            </div>
        </div>
    `;

    content.dataset.activeTab = activeTab;

    content.querySelectorAll('[data-config-tab]').forEach((button) => {
        button.addEventListener('click', () => activateModuleTab(moduleKey, button.dataset.configTab));
    });

    content.querySelectorAll('[data-section-target]').forEach((button) => {
        button.addEventListener('click', () => {
            const target = document.getElementById(button.dataset.sectionTarget);
            if (target) target.scrollIntoView({ behavior: 'smooth', block: 'start' });
        });
    });

    document.getElementById('reset-btn').addEventListener('click', () => {
        const defaults = defaultsFromSchema(schema);
        schema.fields.forEach((field) => {
            const element = findFieldElement(field.path);
            const value = getPath(defaults, field.path);
            if (!element) return;
            if (field.type === 'boolean') element.checked = Boolean(value);
            else if (field.type === 'json') element.value = JSON.stringify(value, field.uiControl === 'tags' ? null : 2);
            else element.value = value;
        });
        content.querySelectorAll('[data-tag-editor]').forEach(renderTagEditor);
        content.querySelectorAll('[data-range-field]').forEach((range) => {
            const target = findFieldElement(range.dataset.rangeField);
            if (target) range.value = target.value;
        });
        updateDirtyState(moduleKey);
        showToast('Defaults loaded into the form. Save to persist and apply them.');
    });

    document.getElementById('save-btn').addEventListener('click', () => saveModule(moduleKey));
    document.getElementById('module-enabled').addEventListener('change', () => updateDirtyState(moduleKey));
    content.querySelectorAll('[data-field]').forEach((element) => {
        element.addEventListener(element.type === 'checkbox' || element.tagName === 'SELECT' ? 'change' : 'input', () => updateDirtyState(moduleKey));
    });

    initializeEnhancedControls(moduleKey);
    updateDirtyState(moduleKey);
}

async function saveModule(moduleKey) {
    const runtime = snapshot.modules[moduleKey];
    let candidate;

    try {
        candidate = readModuleForm(moduleKey);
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
            enabled: candidate.enabled,
            revision: runtime.revision,
            config: candidate.config
        });

        if (!response.ok) {
            if (response.error === 'revision_conflict') showToast('Configuration changed elsewhere. Refresh and review the latest revision.', 'error');
            else if (response.errors && response.errors.length) showToast(response.errors.join(' • '), 'error');
            else showToast(`Save failed: ${response.error || 'unknown error'}`, 'error');
            return;
        }

        snapshot = validateSnapshot(response.snapshot);
        showToast('Database configuration saved and live-applied.', 'success');
        render();
    } catch (error) {
        showToast(`Save failed: ${error.message}`, 'error');
    } finally {
        if (saveButton && saveButton.isConnected) saveButton.textContent = 'Save & apply';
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

function groupModules(groupKey) {
    return Object.keys(snapshot.schemas || {}).filter((key) => snapshot.schemas[key]?.ui?.group === groupKey)
        .sort((a, b) => schemaOrder(a, snapshot.schemas[a]) - schemaOrder(b, snapshot.schemas[b]));
}

function renderGroupSummary(groupKey) {
    const keys = groupModules(groupKey);
    if (!keys.length) {
        selected = Object.keys(snapshot.schemas || {})[0] || 'status';
        return render();
    }

    const firstSchema = snapshot.schemas[keys[0]];
    const groupLabel = firstSchema.ui?.groupLabel || groupKey;
    const aggregate = groupStatus(keys);
    pageTitle.textContent = groupLabel;

    const frameKeys = new Set(['world_density', 'world_hud', 'world_controls', 'world_reticle']);
    const liveFrameModules = keys.filter((key) => frameKeys.has(key) && snapshot.modules[key]?.effective).length;
    const liveNonFrameModules = keys.filter((key) => !frameKeys.has(key) && snapshot.modules[key]?.effective).length;

    content.innerHTML = `
        <section class="module-hero world-summary-hero">
            <div class="hero-copy">
                <h2>${escapeHtml(groupLabel)}</h2>
                <p>Nine independent database modules presented as one compact subsystem. Each module keeps its own revision, live lifecycle and restore boundary.</p>
                <div class="badges">
                    <span class="badge ${aggregate.effective === aggregate.total ? 'live' : aggregate.enabled > 0 ? 'paused' : 'off'}">${aggregate.effective}/${aggregate.total} LIVE</span>
                    <span class="badge revision">${liveFrameModules} frame-capable live</span>
                    <span class="badge revision">${liveNonFrameModules} non-frame live</span>
                </div>
            </div>
        </section>
        <div class="world-summary-grid">
            ${keys.map((key) => {
                const schema = snapshot.schemas[key];
                const runtime = snapshot.modules[key];
                const [label, badgeClass] = runtimeLabel(runtime);
                return `
                    <button class="world-summary-card" type="button" data-summary-module="${escapeHtml(key)}">
                        <div class="summary-card-head">
                            <strong>${escapeHtml(schema.ui?.shortLabel || schema.label)}</strong>
                            <span class="dot ${statusClass(runtime)}"></span>
                        </div>
                        <p>${escapeHtml(schema.description)}</p>
                        <div class="badges"><span class="badge ${badgeClass}">${label}</span><span class="badge revision">Rev ${escapeHtml(runtime.revision)}</span></div>
                    </button>
                `;
            }).join('')}
        </div>
    `;

    content.querySelectorAll('[data-summary-module]').forEach((button) => {
        button.addEventListener('click', () => selectPage(button.dataset.summaryModule));
    });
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
    else if (selected.startsWith('__group:')) renderGroupSummary(selected.slice('__group:'.length));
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
            snapshot = validateSnapshot(message.snapshot);
            const validGroupSelection = selected.startsWith('__group:') && groupModules(selected.slice('__group:'.length)).length > 0;
            if (!snapshot.schemas[selected] && !validGroupSelection && selected !== '__audit') selected = Object.keys(snapshot.schemas)[0] || 'status';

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
            if (selected.startsWith('__group:')) renderGroupSummary(selected.slice('__group:'.length));
        } catch (error) {
            failClosed(error);
        }
    }

    if (message.action === 'runtimePatch' && snapshot && typeof message.moduleKey === 'string' && message.entry && typeof message.entry === 'object') {
        snapshot.modules = snapshot.modules || {};
        snapshot.modules[message.moduleKey] = message.entry;
        try {
            renderNav();
            if (selected === `__group:${snapshot.schemas[message.moduleKey]?.ui?.group}`) renderGroupSummary(snapshot.schemas[message.moduleKey]?.ui?.group);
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
auditNav.addEventListener('click', () => { selected = '__audit'; writeStorage('dex:selected', selected); render(); });

document.addEventListener('keydown', (event) => {
    if (event.key === 'Escape' && uiVisible) {
        setUiVisible(false);
        nui('close').catch((error) => console.error('[dex_smallresources] Close request failed:', error));
    }
});

function boot() {
    setUiVisible(false);
    nui('nuiReady').catch((error) => console.error('[dex_smallresources] NUI readiness handshake failed:', error));
}

if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', boot, { once: true });
else boot();
