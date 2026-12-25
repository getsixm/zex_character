// The photos of the haircuts: 'sheet' opens it with the numbers, 'sheet_photo' brings one photo at a time.
(() => {
  const sheet = document.getElementById('sheet'), photos = document.getElementById('sheet_photos');
  const close = () => {
    if (!sheet.classList.contains('open')) return;
    sheet.classList.remove('open');
    photos.textContent = '';
    fetch(`https://${GetParentResourceName()}/sheet_close`, { method: 'POST', body: '{}' }).catch(() => {});
  };
  document.getElementById('sheet_close').onclick = close;
  addEventListener('keydown', e => { if (e.key === 'Escape') close(); });
  addEventListener('message', ({ data }) => {
    if (data?.action === 'sheet') {
      photos.replaceChildren(...data.numbers.map(n => {
        const photo = document.createElement('figure'), empty = document.createElement('div'), text = document.createElement('figcaption');
        empty.className = 'none';
        text.append(`${n}`, document.createElement('span'));
        photo.append(empty, text);
        return photo;
      }));
      sheet.classList.add('open');
    }
    if (data?.action === 'sheet_photo') {
      const photo = photos.children[data.i - 1];
      if (!photo) return;
      if (!data.image) { photo.firstChild.textContent = '—'; return; }
      const image = document.createElement('img');
      image.src = data.image;
      photo.firstChild.replaceWith(image);
      photo.classList.toggle('moving', data.settled === false);
      photo.querySelector('span').textContent = `${data.ms} ms`;
    }
    if (data?.action === 'sheet_close') close();
  });
})();
