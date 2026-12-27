/**
 * Without configuration, the browser must not request anything from other hosts.
 *
 * Cypress removes the Content-Security-Policy header, so these tests verify that the
 * application itself does not attempt external requests.
 */
describe('external requests', () => {
  let externalRequests;

  beforeEach(() => {
    externalRequests = [];
    cy.intercept('**', request => {
      if (new URL(request.url).origin !== Cypress.config('baseUrl')) {
        externalRequests.push(request.url);
        request.destroy();
      }
    });
  });

  const expectNoExternalRequests = () => {
    // Allow the map to load all resources
    cy.wait(5000);
    cy.window().then(window => {
      const external = window.performance.getEntriesByType('resource')
        .map(entry => entry.name)
        .filter(url => /^https?:/.test(url) && new URL(url).origin !== window.location.origin);
      expect(external, 'external resources').to.deep.equal([]);
    });
    cy.then(() => expect(externalRequests, 'external requests').to.deep.equal([]));
  };

  it('does not request external resources by default', () => {
    cy.visit('/#view=14/52.5134/13.4024');
    cy.get('.maplibregl-ctrl-configuration').should('be.visible');
    expectNoExternalRequests();
  });

  it('ignores external resources of a stored configuration', () => {
    cy.visit('/#view=14/52.5134/13.4024&date=1947', {
      onBeforeLoad: window => window.localStorage.setItem('openrailwaymap-configuration', JSON.stringify({
        backgroundType: 'raster',
        backgroundUrl: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
        backgroundHillShade: true,
        historicalInfrastructure: 'openhistoricalmap',
        newsHash: 'news',
      })),
    });
    cy.get('.maplibregl-ctrl-configuration').should('be.visible');
    expectNoExternalRequests();
  });

  it('hides controls of external resources', () => {
    cy.visit('/#view=14/52.5134/13.4024');
    cy.get('.maplibregl-ctrl-edit').should('not.exist');
    cy.get('.maplibregl-ctrl-configuration').click();
    cy.contains('label', 'Theme').should('be.visible');
    cy.get('#backgroundUrl, #backgroundOpacity, #backgroundHillShadeEnabled, #historicalInfrastructureOpenHistoricalMap, #editorID').should('not.exist');
  });

  it('does not request external resources in the API documentation', () => {
    cy.visit('/api.html');
    cy.contains('OpenRailwayMap API').should('be.visible');
    expectNoExternalRequests();
  });
});
