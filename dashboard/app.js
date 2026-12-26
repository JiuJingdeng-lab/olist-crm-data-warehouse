(() => {
  'use strict';
  const data = window.OLIST_DASHBOARD_DATA;
  const $ = id => document.getElementById(id);
  const escape = value => String(value ?? '—').replace(/[&<>"']/g, c => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
  const num = value => value == null ? '—' : Number(value).toLocaleString('zh-CN', {maximumFractionDigits: 0});
  const decimal = value => value == null ? '—' : Number(value).toLocaleString('zh-CN', {minimumFractionDigits:2, maximumFractionDigits:2});
  const pct = value => value == null ? '—' : `${(value * 100).toFixed(2)}%`;
  const ratio = (a, b) => b ? a / b : null;
  const month = value => String(value).slice(0, 7);
  const sum = (rows, key) => rows.reduce((total, row) => total + Number(row[key] || 0), 0);
  const sortMonth = rows => [...rows].sort((a,b) => a.month.localeCompare(b.month));
  const group = (rows, key, fields) => {
    const map = new Map();
    rows.forEach(row => {
      const id = row[key];
      if (!map.has(id)) map.set(id, {[key]:id, name:row.name || id, ...Object.fromEntries(fields.map(f => [f,0]))});
      const target = map.get(id);
      fields.forEach(field => { target[field] += Number(row[field] || 0); });
    });
    return [...map.values()];
  };
  const kpi = (label, value, unit, note) => `<article class="kpi"><div class="kpi-label">${escape(label)}</div><div class="kpi-value">${escape(value)}<small>${escape(unit || '')}</small></div><div class="kpi-note">${escape(note)}</div></article>`;
  const bars = (items, color = '') => {
    if (!items.length) return '<p class="footnote">当前截止日没有可展示的数据。</p>';
    const max = Math.max(...items.map(x => x.value || 0), 1);
    return `<div class="bars">${items.map(x => `<div class="bar-row"><span class="bar-label" title="${escape(x.label)}">${escape(x.label)}</span><div class="bar-track" aria-hidden="true"><div class="bar-fill ${color}" style="width:${x.value == null ? 0 : Math.max(0, Math.min(100, x.value / max * 100))}%"></div></div><span class="bar-value ${x.value == null ? 'bar-missing' : ''}">${escape(x.display)}</span></div>`).join('')}</div>`;
  };
  const table = (headers, rows, numeric = []) => rows.length ? `<table><thead><tr>${headers.map((h,i) => `<th class="${numeric.includes(i) ? 'numeric' : ''}">${escape(h)}</th>`).join('')}</tr></thead><tbody>${rows.map(row => `<tr>${row.map((cell,i) => `<td class="${numeric.includes(i) ? 'numeric' : ''}">${escape(cell)}</td>`).join('')}</tr>`).join('')}</tbody></table>` : '<p class="footnote">当前截止日没有可展示的数据。</p>';
  const titles = {
    overview:['经营概览','从获客到经营，查看同一统计日的关键指标。'],
    channels:['渠道获客','按首次接触月份，比较各渠道的线索与签约。'],
    sales:['销售成交','按签约月份与销售代表，查看工作量和签约周期。'],
    activation:['商家激活','区分已观察满 30 天与观察时间不足的商家。'],
    operation:['经营与留存','查看完整观察窗口内的商家经营与次月留存。']
  };
  function showPage(page) {
    document.querySelectorAll('.page').forEach(node => { node.hidden = node.id !== page; });
    document.querySelectorAll('.nav-item').forEach(node => {
      const selected = node.dataset.page === page;
      node.classList.toggle('selected', selected);
      if (selected) node.setAttribute('aria-current','page'); else node.removeAttribute('aria-current');
    });
    $('page-title').textContent = titles[page][0];
    $('page-subtitle').textContent = titles[page][1];
    window.scrollTo({top:0, behavior:'auto'});
  }
  document.querySelectorAll('.nav-item').forEach(button => button.addEventListener('click', () => showPage(button.dataset.page)));

  if (!data || !data.snapshots || !Object.keys(data.snapshots).length) {
    $('empty').hidden = false;
    $('date-select').disabled = true;
    return;
  }
  const dates = Object.keys(data.snapshots).sort().reverse();
  if (data.generated_at) $('export-time').textContent = `数据导出：${data.generated_at.replace('T',' ')} · 口径与验收见 docs`;
  $('date-select').innerHTML = dates.map(day => `<option value="${escape(day)}">${escape(day)}</option>`).join('');
  $('dashboard').hidden = false;

  function render(day) {
    const snapshot = data.snapshots[day];
    const channels = snapshot.channels;
    const sales = snapshot.sales;
    const activation = snapshot.activation;
    const operations = sortMonth(snapshot.operation);
    const lifecycle = sortMonth(snapshot.lifecycle);
    const channelTotal = {leads:sum(channels,'leads'), wins:sum(channels,'wins')};
    const actTotal = {signed:sum(activation,'signed'), eligible:sum(activation,'eligible'), short:sum(activation,'short'), activated:sum(activation,'activated')};
    const coverage = activation[0]?.coverage || '未提供';
    const operationCoverage = operations[0]?.coverage || '未提供';
    const lastMonth = operations[0]?.last_month || '未提供';
    const latestOperation = operations[operations.length - 1];
    $('boundary-note').textContent = `激活边界 ${coverage} 00:00（不含）；经营边界 ${operationCoverage}，最后完整月 ${month(lastMonth)}。均为演示假设，不能视为正式业务结果。`;

    $('overview-kpis').innerHTML = [
      kpi('累计线索',num(channelTotal.leads),'条','截至统计日首次接触'),
      kpi('累计签约线索',num(channelTotal.wins),'条',`转化率 ${pct(ratio(channelTotal.wins,channelTotal.leads))}`),
      kpi('30 天可见激活率',pct(ratio(actTotal.activated,actTotal.eligible)),'','仅观察满 30 天 · 演示'),
      kpi('最后完整月活跃',num(latestOperation?.active),'家',`${latestOperation ? month(latestOperation.month) : '—'} · 演示`)
    ].join('');
    const channelMonths = group(channels,'month',['leads','wins']).sort((a,b) => a.month.localeCompare(b.month));
    $('overview-channel-chart').innerHTML = bars(channelMonths.map(r => ({label:month(r.month),value:r.leads,display:num(r.leads)})));
    $('overview-retention-chart').innerHTML = bars(lifecycle.slice(-8).map(r => ({label:month(r.month),value:r.rate,display:pct(r.rate)})), 'blue');

    const byChannel = group(channels,'code',['leads','wins','same']).sort((a,b) => b.leads-a.leads);
    $('channel-kpis').innerHTML = [kpi('线索总数',num(channelTotal.leads),'条','按首次接触日期'),kpi('已签约线索',num(channelTotal.wins),'条','截至所选日期'),kpi('累计签约率',pct(ratio(channelTotal.wins,channelTotal.leads)),'','总签约线索 / 总线索'),kpi('渠道数',num(byChannel.length),'个','包含未知渠道')].join('');
    $('channel-chart').innerHTML = bars(byChannel.map(r => ({label:r.name,value:r.leads,display:num(r.leads)})));
    $('channel-table').innerHTML = table(['渠道','线索','已签约','累计签约率'],byChannel.map(r => [r.name,num(r.leads),num(r.wins),pct(ratio(r.wins,r.leads))]),[1,2,3]);

    const signed = sum(sales,'signed'), valid = sum(sales,'valid');
    const weightedDays = sales.reduce((total,r) => total + Number(r.average || 0)*Number(r.valid || 0),0);
    const salesMonths = group(sales,'month',['signed']).sort((a,b) => a.month.localeCompare(b.month));
    $('sales-kpis').innerHTML = [kpi('签约商家',num(signed),'家','按商家去重'),kpi('有效签约周期',num(valid),'条','排除负值及缺失'),kpi('平均签约周期',valid ? decimal(weightedDays/valid) : '—','天','按有效周期加权'),kpi('销售代表',num(new Set(sales.map(r => r.rep)).size),'位','按签约记录统计')].join('');
    $('sales-chart').innerHTML = bars(salesMonths.map(r => ({label:month(r.month),value:r.signed,display:num(r.signed)})),'blue');
    $('sales-table').innerHTML = table(['签约月','销售代表 ID','签约商家','有效周期','平均天数','中位天数'],[...sales].sort((a,b) => b.month.localeCompare(a.month) || b.signed-a.signed).map(r => [month(r.month),r.rep,num(r.signed),num(r.valid),decimal(r.average),decimal(r.median)]),[2,3,4,5]);

    $('activation-kpis').innerHTML = [kpi('签约商家',num(actTotal.signed),'家','截至所选日期'),kpi('可观察满 30 天',num(actTotal.eligible),'家','进入激活率分母'),kpi('窗口内可见首单',num(actTotal.activated),'家','在可观察商家中'),kpi('30 天可见激活率',pct(ratio(actTotal.activated,actTotal.eligible)),'','交易覆盖边界为假设')].join('');
    const actMonths = group(activation,'month',['eligible','activated']).sort((a,b) => a.month.localeCompare(b.month));
    $('activation-chart').innerHTML = bars(actMonths.map(r => ({label:month(r.month),value:r.activated,display:num(r.activated)})));
    $('activation-explain').innerHTML = `<p>在 ${escape(num(actTotal.signed))} 家签约商家中</p><div class="explain-number">${escape(num(actTotal.short))} <small>家</small></div><p>观察窗口尚不足 30 天，不应计入激活率分母。</p><div class="explain-line"><span>可观察商家</span><strong>${escape(num(actTotal.eligible))}</strong></div><div class="explain-line"><span>其中窗口内有可见首单</span><strong>${escape(num(actTotal.activated))}</strong></div>`;
    $('activation-table').innerHTML = table(['签约月','渠道','已签约','可观察','观察不足','可见首单','激活率'],[...activation].sort((a,b) => b.month.localeCompare(a.month) || b.signed-a.signed).map(r => [month(r.month),r.name,num(r.signed),num(r.eligible),num(r.short),num(r.activated),pct(r.rate)]),[2,3,4,5,6]);

    const last = latestOperation;
    const previousRetention = [...lifecycle].reverse().find(r => r.rate != null);
    $('operation-kpis').innerHTML = [kpi('最后完整月',last ? month(last.month) : '—','','覆盖边界由演示假设确定'),kpi('当月活跃商家',num(last?.active),'家','至少一笔有效订单'),kpi('当月商品金额',last ? decimal(last.amount) : '—','R$','不代表平台收入'),kpi('最近可观察留存',previousRetention ? pct(previousRetention.rate) : '—','',previousRetention ? `${month(previousRetention.month)} 的次月留存` : '次月不完整')].join('');
    $('operation-chart').innerHTML = bars(operations.slice(-10).map(r => ({label:month(r.month),value:r.active,display:num(r.active)})));
    $('retention-chart').innerHTML = bars(lifecycle.slice(-10).map(r => ({label:month(r.month),value:r.rate,display:pct(r.rate)})),'blue');
    $('operation-table').innerHTML = table(['月份','活跃','首次','持续','回流','沉默','商家订单数','商品金额 R$','运费 R$'],[...operations].reverse().map(r => [month(r.month),num(r.active),num(r.first),num(r.continuous),num(r.returning),num(r.silent),num(r.orders),decimal(r.amount),decimal(r.freight)]),[1,2,3,4,5,6,7,8]);
  }
  $('date-select').addEventListener('change', event => render(event.target.value));
  render(dates[0]);
})();
