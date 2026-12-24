// Logs in to a login server through the same AuLoginComm code the game client uses, then logs out.
// Usage: AuLoginTest SERVER ACCOUNT PASSWORD
// Exits 0 when the login is accepted, otherwise with the AuLoginComm::Login result:
// 1=error, 2=login failure, 3=wrong version, 6=account inactive.

#include "augl.h"						// MUST include before QtGui due to OpenGL definitions
#include "auglobal.h"
#include "aulogincomm.h"
#include "dgdata.h"
#include <QCoreApplication>
#include <QCryptographicHash>
#include <cstdio>

int main(int argc, char** argv)
{
	QCoreApplication app(argc, argv);
	const QStringList args = app.arguments();
	if(args.size() != 4)
	{
		fprintf(stderr, "usage: AuLoginTest SERVER ACCOUNT PASSWORD\n");
		return 64;
	}

	// AuLoginComm writes the accepted account into the global data, so it needs a DgData.
	gp_AuGlobal = new AuGlobal("Hazeron Login Test", "Hazeron Freehold", AuGlobal::WebCGI, new DgData);
	g_Au.SetLoginMaster(args[1]);

	AuLoginComm login;
	const int result = login.Login(args[2], QCryptographicHash::hash(args[3].toUtf8(), QCryptographicHash::Sha1));
	if(result == 0)
	{
		printf("Login accepted: account '%s', id %u\n", qPrintable(args[2]), login.AccountId());
		login.Logout();
	}
	else
		printf("Login refused: account '%s', result %d\n", qPrintable(args[2]), result);
	return result;
}
