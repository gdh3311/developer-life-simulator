import { pathToFileURL } from 'node:url';

const samples = [
  { firstName: 'Seojin', lastName: 'Han' },
  { lastName: 'Choi' },
  { firstName: '  Mina', lastName: 'Choi  ' },
  {},
  { firstName: 'Sophie', lastName: 'Lee', nickname: '  soso  ' },
  { firstName: 'Mina', lastName: 'Choi', nickname: '   ' },
];

async function runProfile(path) {
  try {
    const { getDisplayName } = await import(pathToFileURL(path).href);
    if (typeof getDisplayName !== 'function') return null;
    return samples.map((user) => {
      try {
        const name = getDisplayName({ ...user });
        return typeof name === 'string' ? name.slice(0, 160) : null;
      } catch {
        return null;
      }
    });
  } catch {
    return null;
  }
}

const [, , reportedPath, savedPath] = process.argv;
const reported = await runProfile(reportedPath);
const saved = await runProfile(savedPath);
console.log('CODIEN_PROFILE=' + JSON.stringify({ reported, saved }));
