import { execFileSync } from 'node:child_process'
import { existsSync, readFileSync, watchFile } from 'node:fs'
import { createServer } from 'node:http'
import { fileURLToPath } from 'node:url'

const html = new URL('./index.html', import.meta.url)
const catalog = new URL('./dist/index.json', import.meta.url)
if (!existsSync(catalog)) {
  execFileSync('pwsh', ['-NoProfile', '-File', fileURLToPath(new URL('./build.ps1', import.meta.url))], { stdio: 'inherit' })
}

const clients = new Set()
const reload = `<script>
  const updates = new EventSource('/vpm/updates')
  updates.onmessage = () => location.reload()
</script>`

const server = createServer((req, res) => {
  res.setHeader('Cache-Control', 'no-store')
  const path = req.url.split('?')[0]
  if (path === '/' || path === '/vpm') {
    return res.writeHead(302, { Location: '/vpm/' }).end()
  }
  if (path === '/vpm/updates') {
    res.writeHead(200, { 'Content-Type': 'text/event-stream' })
    res.write(': connected\n\n')
    clients.add(res)
    res.on('close', () => clients.delete(res))
    return
  }
  try {
    if (path === '/vpm/' || path === '/vpm/index.html') {
      const page = readFileSync(html, 'utf8').replace('</body>', reload + '</body>')
      return res.writeHead(200, { 'Content-Type': 'text/html; charset=utf-8' }).end(page)
    }
    if (path === '/vpm/index.json') {
      const data = readFileSync(catalog)
      return res.writeHead(200, { 'Content-Type': 'application/json' }).end(data)
    }
    res.writeHead(404).end()
  } catch (error) {
    console.error(error)
    res.writeHead(500).end('Cannot read preview files')
  }
})

server.listen(5173, '127.0.0.1', () => {
  console.log('http://127.0.0.1:5173/vpm/  (Ctrl+C to stop)')
  for (const file of [html, catalog]) {
    watchFile(file, { interval: 300 }, stat => {
      if (stat.size) for (const client of clients) client.write('data: reload\n\n')
    })
  }
})
