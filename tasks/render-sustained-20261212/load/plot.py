"""A separate plot for each clock. No interpolation across captures."""
def chart(results):
    dark,muted,green,orange,blue='#152f37','#46636e','#00796c','#bf5819','#405fc2'
    lines=['<svg xmlns="http://www.w3.org/2000/svg" width="1080" height="736" viewBox="0 0 1080 736">',
           '<rect width="1080" height="736" fill="#f4f7f8"/>',
           '<g font-family="PingFang SC, sans-serif">']
    add=lines.append
    def label(x,y,s,size=16,color=dark,weight=400,anchor='start'):
        add(f'<text x="{x}" y="{y}" text-anchor="{anchor}" font-size="{size}" font-weight="{weight}" fill="{color}">{s}</text>')
    label(36,46,'每日清台   /   同样高的 GPU 利用率，两种不同的负载',28,dark,700)
    label(36,79,'iPhone 16 Pro   ·   2026-11-26   ·   两段独立无线记录   ·   每个点约 1 秒',17,muted)
    for x,color,s in [(40,green,'整机 GPU  %'),(238,orange,'Tiler  %'),(405,blue,'系统屏幕更新  次/秒'),(694,'#f7d7be','GPU 连续采样 ≥ 90% 的最长区段')]:
        add(f'<rect x="{x}" y="105" width="24" height="9" rx="3" fill="{color}"/>')
        label(x+34,116,s)
    for name,cap,step,y,title,key in [('full-game-01',180,30,147,'约 15 杆对局 · 提示后前 180 秒','first180'),
                                     ('aim-02',60,10,412,'连续拖瞄 · 录制开始后 60 秒','selected')]:
        stats,rows=results[name]
        high=stats[key]['ge90']
        seq=stats[key]['longestRun'][90]
        add(f'<rect x="32" y="{y}" width="1016" height="245" rx="12" fill="white"/>')
        label(56,y+36,title,20,dark,650)
        label(1020,y+36,f'全部高负载样点   GPU {high["gpu"]:.1f}%    Tiler {high["tiler"]:.1f}%    屏幕更新 {high["updates"]:.1f}/秒',16,muted,400,'end')
        X=lambda t: 108+900*t/cap
        Y=lambda v:y+202-v*1.4
        add(f'<rect x="{X(seq["first"]):.1f}" y="{Y(100)}" width="{X(seq["last"])-X(seq["first"]):.1f}" height="140" fill="#fff0e4"/>')
        for v in (0,30,60,90,100):
            add(f'<path d="M108 {Y(v)}h900" stroke="#d8e3e5" stroke-dasharray="4 3"/>')
            if v!=100: label(92,Y(v)+5,str(v),14,muted,400,'end')
        for t in range(0,cap+1,step):
            label(X(t),y+226,str(t)+'s',14,muted,400,'middle')
        rows=[a for a in rows if 0<=a[0]<cap]
        for i,color in [(3,orange),(1,green),(4,blue)]:
            xy=' '.join(f'{X(a[0]):.1f},{Y(a[i]):.1f}' for a in rows)
            add(f'<polyline points="{xy}" stroke="{color}" stroke-width="2.2" stroke-linejoin="round" fill="none"/>')
        for t,g,r,l,s in rows:
            add(f'<circle cx="{X(t):.1f}" cy="{Y(g):.1f}" r="2.6" fill="{green}"><title>+{t:.2f}s · GPU {g}% · Renderer {r}% · Tiler {l}% · 屏幕更新 {s}/秒</title></circle>')
    label(38,699,'高负载样点按整机 GPU ≥ 90% 选取。屏幕更新来自系统计数器，不能换算为应用帧率。',16,muted)
    label(38,723,'各计数器可重叠，利用率不能换算为耗电量。曲线连接相邻读数，着色区间只表示相邻样点均达标。',16,muted)
    return '\n'.join(lines+['</g></svg>'])
