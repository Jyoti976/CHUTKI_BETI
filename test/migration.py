"""Run actual schema statements against SQLite, without an Android emulator."""
import sqlite3
import re
from pathlib import Path
sql = re.findall(r"'(CREATE (?:TABLE|INDEX) [^']+)'", Path('lib/vault.dart').read_text())
assert len(sql) == 2
sql.sort(reverse=True)
db = sqlite3.connect(':memory:')
db.execute(sql[0])
db.executemany('INSERT INTO entries(book,payload) VALUES(?,?)',
               [('Personal',b'first'),('Business',b'second'),('Invoices',b'third')])
before = db.execute('select * from entries order by id').fetchall()
db.execute(sql[1])
assert before == db.execute('select * from entries order by id').fetchall()
assert db.execute('pragma integrity_check').fetchone() == ('ok',)
print('v1 to v2 preserved all three payloads')
