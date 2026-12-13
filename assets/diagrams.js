const diagrams = document.querySelectorAll('pre > code.language-mermaid');

if (diagrams.length) {
    import('./pele/pele.js').then(({ mount }) => {
        for (const code of diagrams) {
            const source = code.parentElement;
            const container = document.createElement('div');
            container.className = 'diagram';
            source.before(container);
            mount(container, code.textContent, {
                onRender() {
                    source.hidden = true;
                }
            });
        }
    }).catch(error => {
        console.error('Could not load or render diagrams:', error);
    });
}
