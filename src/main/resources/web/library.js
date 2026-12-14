const content = document.querySelector('#content');
const editor = document.querySelector('#editor');
const notices = document.querySelector('#notification');
const pages = {
  overview: ['Library overview', 'Track your collection and lending activity.'],
  catalog: ['Book catalog', 'Find titles, manage stock, and check availability.'],
  members: ['Members', 'Register members and manage their borrowing access.'],
  circulation: ['Circulation', 'Issue copies, process returns, and follow overdue loans.'],
  reports: ['Reports', 'Explore inventory and borrowing activity.'],
};
const reports = ['Inventory', 'Issued books', 'Overdue books', 'Most borrowed books',
  'Most active members', 'Monthly loans', 'Never borrowed books', 'Category counts'];
const state = { view: 'overview', data: null, failed: false, query: '', report: 1 };
const escape = value => String(value ?? '').replace(/[&<>"']/g, char => (
  { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[char]
));
const icon = name => '<svg class="icon" aria-hidden="true"><use href="#' + name + '"></use></svg>';
const button = (label, action, style = '', glyph = '') =>
  '<button type="button" class="button ' + style + '" data-action="' + action + '">' +
  (glyph ? icon(glyph) : '') + escape(label) + '</button>';
const link = (label, view) => '<a class="link-button" href="#' + view + '">' + escape(label) + icon('arrow') + '</a>';
const badge = (label, type = '') => '<span class="badge ' + type + '">' + escape(label) + '</span>';

async function request(path, fields) {
  const response = await fetch('/api/' + path, fields ? {
    method: 'POST',
    headers: { 'X-Library-Request': 'dashboard' },
    body: new URLSearchParams(fields),
  } : {});
  if (response.status === 401) window.location.assign('/api/app-access');
  const data = await response.json();
  if (!response.ok) throw new Error(data.message || 'The request could not be completed.');
  return data;
}

function notice(message, error = false) {
  notices.textContent = message;
  notices.hidden = !message;
  notices.classList.toggle('is-error', error);
}

async function refresh() {
  const connection = document.querySelector('#connection');
  try {
    state.data = await request('dashboard');
    state.failed = false;
    connection.textContent = 'Library connected';
  } catch (error) {
    state.failed = true;
    connection.textContent = 'Library unavailable';
    notice(error.message, true);
  }
  connection.prepend(document.createElement('span'));
  connection.classList.toggle('is-error', state.failed);
  render();
}

function heading(title, description, action = '') {
  return '<div class="section-heading"><div><h2>' + escape(title) + '</h2>' +
    (description ? '<p>' + escape(description) + '</p>' : '') + '</div>' + action + '</div>';
}

function table(headers, rows, empty = 'No records found.') {
  if (!rows.length) return '<p class="empty">' + escape(empty) + '</p>';
  return '<div class="table-wrap" tabindex="0"><table><thead><tr>' +
    headers.map(name => '<th scope="col">' + escape(name) + '</th>').join('') +
    '</tr></thead><tbody>' + rows.map(row => '<tr>' + row.map(cell => '<td>' + cell + '</td>').join('') + '</tr>').join('') +
    '</tbody></table></div>';
}

function bookTable(books, edit = false) {
  const columns = ['Title', 'Category', 'Availability'];
  if (edit) columns.push('ISBN', 'Publisher', 'Actions');
  return table(columns, books.map(book => {
    const title = '<div class="book-title"><i class="spine tone-' + (book.id % 4) + '" aria-hidden="true"></i><div><strong>' +
      escape(book.title) + '</strong><small>' + escape(book.author) + '</small></div></div>';
    const row = [title, escape(book.category), badge(book.availableCopies + ' of ' + book.totalCopies,
      book.availableCopies ? '' : 'warning')];
    if (edit) row.push(escape(book.isbn), escape(book.publisher), '<div class="actions">' +
      button('Edit', 'book-edit:' + book.id, 'small') + button('Delete', 'book-delete:' + book.id, 'small') + '</div>');
    return row;
  }), 'No matching books.');
}

function loanRows() {
  const overdue = new Set(state.data.overdue.slice(1).map(row => row[0]));
  return state.data.loans.slice(1).map(([id, , title, member, issued, due]) =>
    ({ id, title, member, issued, due, overdue: overdue.has(id) }));
}

function overview() {
  const { books, overdue } = state.data;
  const loans = loanRows();
  const metrics = [
    ['Catalog titles', books.length, 'books', ''],
    ['Available copies', books.reduce((sum, book) => sum + book.availableCopies, 0), 'check', 'availability'],
    ['Active loans', loans.length, 'loan', 'loan'],
    ['Overdue loans', overdue.length - 1, 'clock', 'overdue'],
  ];
  const cards = metrics.map(([label, value, glyph, style]) => '<article class="metric"><span class="card-icon ' + style +
    '">' + icon(glyph) + '</span><div><strong>' + value + '</strong><small>' + label + '</small></div></article>').join('');
  const recent = loans.slice(0, 5).map(loan => '<li><div><strong>' + escape(loan.title) + '</strong><small>' +
    escape(loan.member) + ' · Due ' + escape(loan.due) + '</small></div>' +
    badge(loan.overdue ? 'Overdue' : 'On loan', loan.overdue ? 'warning' : 'neutral') + '</li>').join('');
  return '<section class="hero"><div class="hero-content"><h2>Manage your library</h2>' +
    '<p>Add a title or check out a copy to a member.</p><div class="actions">' +
    button('Add book', 'book-add', 'primary', 'plus') + button('Issue book', 'issue', '', 'loan') +
    '</div></div><div class="bookend" aria-hidden="true"><i></i><i></i><i></i><i></i><i></i><i></i></div></section>' +
    '<div class="stats">' + cards + '</div><div class="split"><section class="panel">' +
    heading('Catalog', '', link('All books', 'catalog')) + bookTable(books.slice(0, 6)) +
    '</section><section class="panel">' + heading('Active loans', '', link('View loans', 'circulation')) +
    (recent ? '<ul class="loan-list">' + recent + '</ul>' : '<p class="empty">No active loans.</p>') + '</section></div>';
}

function catalogResults() {
  const query = state.query.trim().toLowerCase();
  return bookTable(state.data.books.filter(book =>
    [book.title, book.author, book.isbn, book.category].some(value => value.toLowerCase().includes(query))), true);
}

function catalog() {
  return '<div class="form-tools"><label class="search-box">' + icon('search') +
    '<span class="visually-hidden">Search books</span><input id="book-search" type="search" placeholder="Search title, author, ISBN, or category" value="' +
    escape(state.query) + '"></label>' + button('Add book', 'book-add', 'primary', 'plus') +
    '</div><section class="panel">' + heading('Books', '') + '<div id="catalog-results">' + catalogResults() + '</div></section>';
}

function members() {
  return '<section class="panel">' + heading('Library members', '', button('Register member', 'member-add', 'primary', 'plus')) +
    table(['Name', 'Contact', 'Registered', 'Membership', 'Actions'], state.data.members.map(member => [
      '<strong>' + escape(member.name) + '</strong>',
      escape(member.email) + '<small>' + escape(member.phone) + '</small>', escape(member.registered),
      badge(member.status === 'ACTIVE' ? 'Active' : 'Inactive', member.status === 'ACTIVE' ? '' : 'neutral'),
      '<div class="actions">' + button('Edit', 'member-edit:' + member.id, 'small') +
      button(member.status === 'ACTIVE' ? 'Deactivate' : 'Activate', 'member-status:' + member.id, 'small') + '</div>',
    ]), 'No members registered.') + '</section>';
}

function circulation() {
  return '<section class="panel">' + heading('Active loans', '', button('Issue book', 'issue', 'primary', 'loan')) +
    table(['Title', 'Borrower', 'Issued', 'Due', 'Status', 'Actions'], loanRows().map(loan => [
      '<strong>' + escape(loan.title) + '</strong>', escape(loan.member), escape(loan.issued), escape(loan.due),
      badge(loan.overdue ? 'Overdue' : 'On loan', loan.overdue ? 'warning' : ''),
      button('Return', 'return:' + loan.id, 'small'),
    ]), 'No active loans.') + '</section>';
}

async function loadReport() {
  const target = document.querySelector('#report-results');
  if (!target) return;
  const selected = state.report;
  target.textContent = 'Loading report…';
  target.classList.add('empty');
  try {
    const [columns, ...rows] = await request('reports?report=' + selected);
    if (state.report === selected) {
      target.classList.remove('empty');
      target.innerHTML = table(columns.map(value => value.replaceAll('_', ' ')), rows.map(row => row.map(escape)));
    }
  } catch (error) {
    if (state.report === selected) target.textContent = error.message;
  }
}

function reportView() {
  return '<div class="form-tools"><label>Report <select id="report" class="select">' +
    reports.map((title, index) => '<option value="' + (index + 1) + '"' + (index + 1 === state.report ? ' selected' : '') + '>' +
      escape(title) + '</option>').join('') +
    '</select></label></div><section class="panel">' + heading('Report results', '') + '<div id="report-results" aria-live="polite"></div></section>';
}

function render() {
  for (const entry of document.querySelectorAll('[data-view]')) {
    if (entry.dataset.view === state.view) entry.setAttribute('aria-current', 'page');
    else entry.removeAttribute('aria-current');
  }
  const [title, description] = pages[state.view];
  const date = new Intl.DateTimeFormat('en-GB', { dateStyle: 'medium' }).format(new Date());
  document.querySelector('#page-header').innerHTML = '<div><h1>' + title + '</h1><p>' + description +
    '</p></div><span class="date">' + icon('calendar') + escape(date) + '</span>';
  if (!state.data) {
    content.setAttribute('aria-busy', String(!state.failed));
    content.innerHTML = state.failed ? '<div class="panel empty">' + button('Retry connection', 'retry') + '</div>'
      : '<div class="panel empty">Loading library records…</div>';
    return;
  }
  content.setAttribute('aria-busy', 'false');
  const renderView = { overview, catalog, members, circulation, reports: reportView }[state.view];
  content.innerHTML = renderView();
  if (state.view === 'reports') loadReport();
}

function field(label, name, value = '', options = '') {
  return '<label class="field ' + (name === 'title' || name === 'email' ? 'full' : '') + '">' + escape(label) +
    '<input name="' + name + '" value="' + escape(value) + '" required ' + options + '></label>';
}

function picker(label, name, entries) {
  return '<label class="field full">' + escape(label) + '<select name="' + name + '" required><option value="">Select ' +
    escape(label.toLowerCase()) + '</option>' + entries.map(([id, title]) =>
    '<option value="' + id + '">' + escape(title) + '</option>').join('') + '</select></label>';
}

function openForm({ title, path, action, id, fields, text, submit, danger }) {
  editor.innerHTML = '<div class="dialog-heading"><h2 id="editor-title">' + escape(title) +
    '</h2><button class="button small" type="button" data-action="close" aria-label="Close">' + icon('close') + '</button></div>' +
    '<form data-path="' + path + '"><input type="hidden" name="action" value="' + action + '">' +
    (id ? '<input type="hidden" name="id" value="' + id + '">' : '') +
    (text ? '<p class="muted">' + escape(text) + '</p>' : '') +
    '<div class="form-grid">' + (fields || '') + '</div><p class="form-error" role="alert" hidden></p>' +
    '<div class="actions dialog-actions">' + button('Cancel', 'close') +
    '<button class="button ' + (danger ? 'danger' : 'primary') + '" type="submit">' + escape(submit) + '</button></div></form>';
  editor.showModal();
}

function openBook(book) {
  openForm({ title: book ? 'Edit book' : 'Add book', path: 'books', action: book ? 'edit' : 'add', id: book?.id,
    fields: field('Title', 'title', book?.title, 'maxlength="200"') + field('Author', 'author', book?.author, 'maxlength="150"') +
      field('ISBN', 'isbn', book?.isbn, 'maxlength="20"') + field('Category', 'category', book?.category, 'maxlength="80"') +
      field('Publisher', 'publisher', book?.publisher, 'maxlength="150"') +
      field('Total copies', 'copies', book?.totalCopies ?? 1, 'type="number" min="0"'),
    submit: book ? 'Save changes' : 'Add book' });
}

function openMember(member) {
  openForm({ title: member ? 'Edit member' : 'Register member', path: 'members', action: member ? 'edit' : 'add', id: member?.id,
    fields: field('Name', 'name', member?.name, 'maxlength="150"') +
      field('Email', 'email', member?.email, 'type="email" maxlength="254"') +
      field('Phone', 'phone', member?.phone, 'type="tel" maxlength="16"'), submit: member ? 'Save changes' : 'Register member' });
}

function openIssue() {
  const books = state.data.books.filter(book => book.availableCopies > 0);
  const members = state.data.members.filter(member => member.status === 'ACTIVE');
  if (!books.length || !members.length) {
    notice('Issuing requires an available copy and an active member.', true);
    return;
  }
  openForm({ title: 'Issue book', path: 'circulation', action: 'issue', submit: 'Issue book',
    fields: picker('Book', 'book', books.map(book => [book.id, book.title + ' (' + book.availableCopies + ' available)'])) +
      picker('Member', 'member', members.map(member => [member.id, member.name + ' (#' + member.id + ')'])) +
      field('Loan period in days', 'days', 14, 'type="number" min="1" max="90"') });
}

document.addEventListener('click', event => {
  const control = event.target.closest('button[data-action]');
  if (!control) return;
  const [action, id] = control.dataset.action.split(':');
  if (action === 'close') { editor.close(); return; }
  if (action === 'retry') { notice(''); refresh(); return; }
  if (!state.data) return;
  const book = state.data.books.find(item => String(item.id) === id);
  const member = state.data.members.find(item => String(item.id) === id);
  switch (action) {
    case 'book-add': openBook(); break;
    case 'book-edit': if (book) openBook(book); break;
    case 'book-delete':
      if (book) openForm({ title: 'Delete book', path: 'books', action: 'delete', id,
        text: 'Delete “' + book.title + '” from the catalog?', submit: 'Delete book', danger: true });
      break;
    case 'member-add': openMember(); break;
    case 'member-edit': if (member) openMember(member); break;
    case 'member-status':
      if (member) {
        const status = member.status === 'ACTIVE' ? 'INACTIVE' : 'ACTIVE';
        const verb = status === 'ACTIVE' ? 'Activate' : 'Deactivate';
        openForm({ title: verb + ' member', path: 'members', action: 'status', id,
          fields: '<input type="hidden" name="status" value="' + status + '">',
          text: verb + ' membership for ' + member.name + '?', submit: verb + ' member' });
      }
      break;
    case 'issue': openIssue(); break;
    case 'return':
      openForm({ title: 'Return book', path: 'circulation', action: 'return', id,
        text: 'Record the return and make this copy available again?', submit: 'Confirm return' });
      break;
  }
});

editor.addEventListener('cancel', event => {
  if (editor.querySelector('button[type="submit"]:disabled')) event.preventDefault();
});
editor.addEventListener('submit', async event => {
  event.preventDefault();
  const form = event.target;
  const errorMessage = form.querySelector('.form-error');
  const controls = editor.querySelectorAll('button');
  if (form.querySelector('button[type="submit"]').disabled) return;
  controls.forEach(control => { control.disabled = true; });
  errorMessage.hidden = true;
  try {
    const result = await request(form.dataset.path, new FormData(form));
    editor.close();
    notice(result.message);
    await refresh();
  } catch (error) {
    errorMessage.textContent = error.message;
    errorMessage.hidden = false;
  } finally {
    controls.forEach(control => { control.disabled = false; });
  }
});
content.addEventListener('input', event => {
  if (event.target.id !== 'book-search') return;
  state.query = event.target.value;
  document.querySelector('#catalog-results').innerHTML = catalogResults();
});
content.addEventListener('change', event => {
  if (event.target.id !== 'report') return;
  state.report = Number(event.target.value);
  loadReport();
});

function navigate() {
  const view = location.hash.slice(1);
  if (view === 'work') return;
  state.view = Object.hasOwn(pages, view) ? view : 'overview';
  notice('');
  render();
}

window.addEventListener('hashchange', navigate);
navigate();
refresh();
