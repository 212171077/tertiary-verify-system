import { test,expect,loginApi,getApi,postApi,db,sql,screenshot } from '../fixtures/test';

test('real dashboard counts, own tasks and admin-only mail logs',async({page,request,signIn},info)=>{
  const admin=await loginApi(request,'admin'), worker=await loginApi(request,'worker');
  const cards=await getApi(request,'dashboard_cards_report',admin.token);
  expect(cards.reportedInstitutions).toBe(Number(db('SELECT COUNT(*) FROM reported_institutions WHERE deleted=0')));
  expect(cards.underInvestigationInstitutions).toBe(Number(db('SELECT COUNT(*) FROM reported_institutions WHERE deleted=0 AND status=1')));
  const headers={Authorization:'Bearer '+worker.token};
  for(const endpoint of ['find_all_mailLogs','find_pending_email','find_app_config_value/MAIL_PASS','find_task_chart/'+admin.id,'find_tasks_by_user_id/'+admin.id]){
    expect((await request.get('/api/tertiary_verify/'+endpoint,{headers})).status()).toBe(403);
  }
  const own=await getApi(request,'find_task_chart/'+worker.id,worker.token);
  expect(own.displayMessage).toMatch(/You have completed/);
  await signIn('worker');
  await expect(page.locator('.overview-box-value').first()).toHaveText(String(cards.reportedInstitutions));
  await expect(page.getByRole('heading',{name:'All Mail Logs'})).toHaveCount(0);
  await expect(page.getByRole('heading',{name:'Pending Emails'})).toHaveCount(0);
  await screenshot(page,'ordinary-user-dashboard',info);
  expect(Array.isArray(await getApi(request,'find_all_mailLogs',admin.token))).toBe(true);
});

test('real day, month and year statistics reflect persisted current data',async({request},info)=>{
  const admin=await loginApi(request,'admin');
  const title='E2E Statistic '+info.project.name;
  for(const suffix of ['one','two']) {
    expect((await postApi(request,'save_statistic',admin.token,{echoRef:'stat-'+info.project.name+'-'+suffix,title,description:'Synthetic chart statistic',channel:'test'})).status()).toBe(200);
  }
  await expect.poll(()=>db('SELECT COUNT(*) FROM statistic WHERE title='+sql(title))).toBe('2');
  const now=new Date();
  const date=[String(now.getUTCDate()).padStart(2,'0'),String(now.getUTCMonth()+1).padStart(2,'0'),now.getUTCFullYear()].join('-');
  for(const endpoint of ['get_bar_graph_stats_data_for_date/'+date,'get_bar_graph_stats_data_for_month/'+(now.getUTCMonth()+1),'get_bar_graph_stats_data_for_year/'+now.getUTCFullYear()]){
    const chart=await getApi(request,endpoint,admin.token);
    const i=chart.labels.indexOf(title);expect(i).toBeGreaterThanOrEqual(0);
    expect(chart.datasets[0].data[i]).toBe(2);
  }
  const yearly=await getApi(request,'get_chart_stats_data_for_year/'+now.getUTCFullYear(),admin.token);
  expect(yearly.datasets.filter((d:any)=>d.label===title)).toHaveLength(1);
  expect(yearly.datasets.find((d:any)=>d.label===title).data[now.getUTCMonth()]).toBe(2);
  for(const endpoint of ['get_bar_graph_stats_data_for_date/31-02-2026','get_bar_graph_stats_data_for_month/13']){
    expect((await request.get('/api/tertiary_verify/'+endpoint,{headers:{Authorization:'Bearer '+admin.token}})).status()).toBe(400);
  }
});
