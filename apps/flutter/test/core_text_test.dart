import 'package:flutter_test/flutter_test.dart';
import 'package:squirken/core_text.dart';
import 'package:squirken/l10n/l10n.dart';

void main() {
  tearDown(() => L10n.preference = AppLanguage.system);

  test('English passes through untouched', () {
    L10n.preference = AppLanguage.en;
    expect(CoreText.translate('Checked out main'), 'Checked out main');
  });

  test('known core messages are rebuilt in French', () {
    L10n.preference = AppLanguage.fr;
    expect(CoreText.translate('Already up to date'), tr('Already up to date'));
    expect(CoreText.translate('Already up to date'), isNot('Already up to date'));
    // Positional arguments keep their order.
    expect(CoreText.translate('Fetched 2 of 3 repositories'), 'Fetch effectué : 2 dépôts sur 3');
    expect(CoreText.translate('Reset (hard) to abc1234'), contains('abc1234'));
  });

  test('pull request notices translate with their forge reason', () {
    L10n.preference = AppLanguage.fr;
    expect(CoreText.translate("Couldn't merge #7: the token was not accepted"),
        "Impossible de merger #7 : le jeton n'a pas été accepté");
    expect(CoreText.translate('Merged pull request #7'), 'Pull request #7 mergée');
  });

  test('actions notices translate with their forge reason', () {
    L10n.preference = AppLanguage.fr;
    expect(CoreText.translate('Started Deploy on main'), 'Deploy lancé sur main');
    expect(CoreText.translate("Couldn't cancel CI #12: the token was not accepted"),
        "Impossible d'annuler CI #12 : le jeton n'a pas été accepté");
    expect(CoreText.translate('Fill in env first.'), "Renseignez d'abord env.");
  });

  test('bulk failures translate each part', () {
    L10n.preference = AppLanguage.fr;
    final out = CoreText.translate('repo-a: needs a merge');
    expect(out, startsWith('repo-a: '));
    expect(out, isNot(contains('needs a merge')));
  });

  test('unknown text passes through', () {
    L10n.preference = AppLanguage.fr;
    expect(CoreText.translate('remote: something odd'), startsWith('remote: '));
    expect(CoreText.translate('libgit2 says hi'), 'libgit2 says hi');
  });
}
